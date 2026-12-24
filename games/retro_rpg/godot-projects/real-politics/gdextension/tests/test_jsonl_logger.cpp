#define DOCTEST_CONFIG_NO_EXCEPTIONS_BUT_WITH_ALL_ASSERTS
#define DOCTEST_CONFIG_IMPLEMENT_WITH_MAIN
#include "doctest.h"

#include "jsonl_logger.h"

#include <chrono>
#include <filesystem>
#include <fstream>
#include <string>
#include <vector>

namespace {

std::filesystem::path temporary_path(const std::string& suffix) {
	const auto stamp = std::chrono::steady_clock::now().time_since_epoch().count();
	return std::filesystem::temp_directory_path() / ("real_politics_" + std::to_string(stamp) + suffix);
}

std::vector<std::string> read_lines(const std::filesystem::path& path) {
	std::ifstream input(path);
	std::vector<std::string> lines;
	std::string line;
	while (std::getline(input, line)) {
		if (!line.empty()) {
			lines.push_back(line);
		}
	}
	return lines;
}

} // namespace

TEST_CASE("jsonl logger writes required fields and escapes strings") {
	const std::filesystem::path path = temporary_path(".jsonl");
	std::filesystem::remove(path);

	JsonlLogger logger;
	REQUIRE(logger.open(path.string(), false));
	REQUIRE(logger.is_open());
	REQUIRE(logger.log("INFO", "native", "phase0_smoke", "hello \"world\"\nline2", 42));
	logger.close();

	const std::vector<std::string> lines = read_lines(path);
	REQUIRE(lines.size() == 1);
	const std::string& line = lines[0];
	CHECK(line.front() == '{');
	CHECK(line.back() == '}');
	CHECK(line.find("\"timestamp\":\"") != std::string::npos);
	CHECK(line.find("\"level\":\"INFO\"") != std::string::npos);
	CHECK(line.find("\"subsystem\":\"native\"") != std::string::npos);
	CHECK(line.find("\"event_id\":\"phase0_smoke\"") != std::string::npos);
	CHECK(line.find("\"frame_ms\":42") != std::string::npos);
	CHECK(line.find("\"ram_mb\":") != std::string::npos);
	CHECK(line.find("hello \\\"world\\\"\\nline2") != std::string::npos);
	CHECK(line.find('\n') == std::string::npos);

	std::filesystem::remove(path);
}

TEST_CASE("jsonl logger appends and validates open state") {
	const std::filesystem::path path = temporary_path("_append.jsonl");
	std::filesystem::remove(path);

	JsonlLogger logger;
	CHECK_FALSE(logger.log("INFO", "native", "closed", "", 0));
	CHECK_FALSE(logger.last_error().empty());

	REQUIRE(logger.open(path.string(), true));
	REQUIRE(logger.log("DEBUG", "test", "first", "", 1));
	REQUIRE(logger.log("WARN", "test", "second", "append", 2));
	logger.close();

	REQUIRE(logger.open(path.string(), true));
	REQUIRE(logger.log("INFO", "test", "third", "", 3));
	logger.close();

	const std::vector<std::string> lines = read_lines(path);
	REQUIRE(lines.size() == 3);
	CHECK(lines[0].find("\"event_id\":\"first\"") != std::string::npos);
	CHECK(lines[1].find("\"event_id\":\"second\"") != std::string::npos);
	CHECK(lines[2].find("\"event_id\":\"third\"") != std::string::npos);

	std::filesystem::remove(path);
}

TEST_CASE("jsonl logger rejects empty paths and creates parent directories") {
	JsonlLogger logger;
	CHECK_FALSE(logger.open("", false));
	CHECK_FALSE(logger.last_error().empty());

	const std::filesystem::path directory = temporary_path("_dir");
	const std::filesystem::path path = directory / "nested" / "trace.jsonl";
	std::filesystem::remove_all(directory);
	REQUIRE(logger.open(path.string(), false));
	REQUIRE(logger.log("INFO", "native", "nested", "", 0));
	logger.close();
	CHECK(std::filesystem::exists(path));
	std::filesystem::remove_all(directory);
}
