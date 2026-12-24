#ifndef REAL_POLITICS_JSONL_LOGGER_H
#define REAL_POLITICS_JSONL_LOGGER_H

#include <fstream>
#include <mutex>
#include <string>

/**
 * Para qué sirve: logger C++20 puro que escribe una línea JSON por evento con timestamp y RSS de proceso.
 * Quién la usa: NativeLogger y los tests unitarios de la Fase 0.
 * Necesita: ruta de archivo escribible; usa mutex interno y flush por línea; no lanza excepciones a Godot.
 * No hace: no rota archivos, no envía telemetría remota y no conoce conceptos del juego.
 */
class JsonlLogger {
public:
	JsonlLogger() = default;
	~JsonlLogger();

	JsonlLogger(const JsonlLogger&) = delete;
	JsonlLogger& operator=(const JsonlLogger&) = delete;

	bool open(const std::string& path, bool append = true);
	void close();
	bool is_open() const;

	bool log(const std::string& level, const std::string& subsystem, const std::string& event_id, const std::string& message = "", int frame_ms = 0);

	const std::string& path() const;
	const std::string& last_error() const;

private:
	mutable std::mutex mutex_;
	std::ofstream stream_;
	std::string path_;
	std::string last_error_;
	bool open_ = false;

	static std::string now_iso8601();
	static std::string escape_json(const std::string& value);
	static double current_ram_mb();
};

#endif
