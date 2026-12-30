#pragma once
#include <expected>
#include <filesystem>
#include <optional>
#include <string>

// Everything the app remembers. It is one file, so Import and Export are copies of it.
struct Settings
{
    bool checkForUpdates = false;
    bool rememberWindow = true;
    std::wstring page;
    std::optional<int> left;
    std::optional<int> top;

    static Settings load();
    // The error is a message for the user.
    static std::expected<Settings, std::wstring> read(const std::filesystem::path& path);
    std::expected<void, std::wstring> write(const std::filesystem::path& path) const;
    std::expected<void, std::wstring> save() const;
};

std::wstring environmentVariable(const wchar_t* name);
std::filesystem::path settingsFolder();
