#include "jsonl_logger.h"

#include <chrono>
#include <cmath>
#include <cstdio>
#include <ctime>
#include <filesystem>
#include <iomanip>
#include <locale>
#include <sstream>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <psapi.h>
#elif defined(__linux__)
#include <unistd.h>
#elif defined(__APPLE__)
#include <sys/resource.h>
#endif

JsonlLogger::~JsonlLogger() {
	close();
}

bool JsonlLogger::open(const std::string& path, bool append) {
	std::lock_guard<std::mutex> lock(mutex_);
	if (stream_.is_open()) {
		stream_.flush();
		stream_.close();
	}
	open_ = false;
	last_error_.clear();
	if (path.empty()) {
		last_error_ = "empty log path";
		return false;
	}

	const std::filesystem::path fs_path(path);
	const std::filesystem::path parent = fs_path.parent_path();
	if (!parent.empty()) {
		std::error_code error_code;
		std::filesystem::create_directories(parent, error_code);
		if (error_code) {
			last_error_ = "failed to create log directory: " + error_code.message();
			return false;
		}
	}

	std::ios::openmode mode = std::ios::out;
	mode |= append ? std::ios::app : std::ios::trunc;
	stream_.open(fs_path, mode);
	if (!stream_.is_open()) {
		last_error_ = "failed to open log file: " + path;
		return false;
	}

	path_ = path;
	open_ = true;
	return true;
}

void JsonlLogger::close() {
	std::lock_guard<std::mutex> lock(mutex_);
	if (stream_.is_open()) {
		stream_.flush();
		stream_.close();
	}
	open_ = false;
}

bool JsonlLogger::is_open() const {
	std::lock_guard<std::mutex> lock(mutex_);
	return open_ && stream_.is_open();
}

bool JsonlLogger::log(const std::string& level, const std::string& subsystem, const std::string& event_id, const std::string& message, int frame_ms) {
	std::lock_guard<std::mutex> lock(mutex_);
	if (!open_ || !stream_.is_open()) {
		last_error_ = "log file is not open";
		return false;
	}

	std::ostringstream line;
	line.imbue(std::locale::classic());
	line << "{\"timestamp\":\"" << escape_json(now_iso8601())
		 << "\",\"level\":\"" << escape_json(level)
		 << "\",\"subsystem\":\"" << escape_json(subsystem)
		 << "\",\"event_id\":\"" << escape_json(event_id)
		 << "\",\"frame_ms\":" << frame_ms
		 << ",\"ram_mb\":" << std::fixed << std::setprecision(2) << current_ram_mb()
		 << ",\"message\":\"" << escape_json(message)
		 << "\"}\n";

	stream_ << line.str();
	stream_.flush();
	if (!stream_.good()) {
		last_error_ = "failed to write log line";
		return false;
	}
	return true;
}

const std::string& JsonlLogger::path() const {
	return path_;
}

const std::string& JsonlLogger::last_error() const {
	return last_error_;
}

std::string JsonlLogger::now_iso8601() {
	const auto now = std::chrono::system_clock::now();
	const auto time = std::chrono::system_clock::to_time_t(now);
	const auto millis = std::chrono::duration_cast<std::chrono::milliseconds>(now.time_since_epoch()) % 1000;

	std::tm utc{};
#if defined(_WIN32)
	gmtime_s(&utc, &time);
#else
	gmtime_r(&time, &utc);
#endif

	char date_time[32];
	std::strftime(date_time, sizeof(date_time), "%Y-%m-%dT%H:%M:%S", &utc);
	char result[48];
	std::snprintf(result, sizeof(result), "%s.%03dZ", date_time, static_cast<int>(millis.count()));
	return std::string(result);
}

std::string JsonlLogger::escape_json(const std::string& value) {
	std::string escaped;
	escaped.reserve(value.size() + 8);
	for (const unsigned char character : value) {
		switch (character) {
			case '"':
				escaped += "\\\"";
				break;
			case '\\':
				escaped += "\\\\";
				break;
			case '\n':
				escaped += "\\n";
				break;
			case '\r':
				escaped += "\\r";
				break;
			case '\t':
				escaped += "\\t";
				break;
			case '\b':
				escaped += "\\b";
				break;
			case '\f':
				escaped += "\\f";
				break;
			default:
				if (character < 0x20) {
					char control[8];
					std::snprintf(control, sizeof(control), "\\u%04x", static_cast<unsigned int>(character));
					escaped += control;
				} else {
					escaped += static_cast<char>(character);
				}
				break;
		}
	}
	return escaped;
}

double JsonlLogger::current_ram_mb() {
#if defined(_WIN32)
	PROCESS_MEMORY_COUNTERS counters{};
	if (GetProcessMemoryInfo(GetCurrentProcess(), &counters, sizeof(counters)) == 0) {
		return 0.0;
	}
	return static_cast<double>(counters.WorkingSetSize) / (1024.0 * 1024.0);
#elif defined(__linux__)
	std::ifstream statm("/proc/self/statm");
	long pages_total = 0;
	long pages_resident = 0;
	if (!(statm >> pages_total >> pages_resident)) {
		return 0.0;
	}
	const long page_size = sysconf(_SC_PAGESIZE);
	if (page_size <= 0) {
		return 0.0;
	}
	return static_cast<double>(pages_resident * page_size) / (1024.0 * 1024.0);
#elif defined(__APPLE__)
	struct rusage usage{};
	if (getrusage(RUSAGE_SELF, &usage) != 0) {
		return 0.0;
	}
	return static_cast<double>(usage.ru_maxrss) / (1024.0 * 1024.0);
#else
	return 0.0;
#endif
}
