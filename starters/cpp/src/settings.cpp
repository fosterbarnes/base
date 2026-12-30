#include "settings.h"

#include <fstream>
#include <iterator>
#include <windows.h>
#include <shlobj.h>
#include <winrt/base.h>
#include <winrt/Windows.Data.Json.h>
#include <winrt/Windows.Foundation.Collections.h>

using namespace winrt::Windows::Data::Json;

static constexpr wchar_t appName[] = L"starter";
static constexpr int formatVersion = 1;

std::wstring environmentVariable(const wchar_t* name)
{
    std::wstring value(GetEnvironmentVariableW(name, nullptr, 0), L'\0');
    if (!value.empty())
        value.resize(GetEnvironmentVariableW(name, value.data(), static_cast<DWORD>(value.size())));
    return value;
}

std::filesystem::path settingsFolder()
{
    // APP_DATA_DIR keeps tests away from the real settings.
    if (auto folder = environmentVariable(L"APP_DATA_DIR"); !folder.empty())
        return folder;
    PWSTR path = nullptr;
    winrt::check_hresult(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr, &path));
    std::filesystem::path folder = path;
    CoTaskMemFree(path);
    return folder / appName;
}

Settings Settings::load()
{
    const auto path = settingsFolder() / L"settings.json";
    if (!std::filesystem::exists(path))
        return {};
    if (auto settings = read(path))
        return *settings;
    // Keep a file that can't be read, so the next save doesn't erase it.
    MoveFileExW(path.c_str(), (path.wstring() + L".bad").c_str(), MOVEFILE_REPLACE_EXISTING);
    return {};
}

std::expected<Settings, std::wstring> Settings::read(const std::filesystem::path& path)
{
    std::ifstream file(path, std::ios::binary);
    if (!file)
        return std::unexpected(L"Can't read the file.");
    const std::string text(std::istreambuf_iterator<char>(file), {});

    try
    {
        JsonObject json;
        if (!JsonObject::TryParse(winrt::to_hstring(text), json))
            return std::unexpected(L"That file is not a settings file.");
        if (json.GetNamedString(L"app", L"") != appName)
            return std::unexpected(std::wstring(L"That file has no ") + appName + L" settings.");
        const double format = json.GetNamedNumber(L"format", 0);
        if (format < 1 || format > formatVersion)
            return std::unexpected(std::wstring(L"That file is from a newer version of ") + appName + L".");

        const auto number = [&](const wchar_t* name) -> std::optional<int>
        {
            const auto value = json.TryLookup(name);
            if (!value || value.ValueType() != JsonValueType::Number)
                return std::nullopt;
            return static_cast<int>(value.GetNumber());
        };
        const auto page = json.TryLookup(L"page");
        Settings settings;
        settings.checkForUpdates = json.GetNamedBoolean(L"checkForUpdates", false);
        settings.rememberWindow = json.GetNamedBoolean(L"rememberWindow", true);
        if (page && page.ValueType() == JsonValueType::String)
            settings.page = page.GetString();
        settings.left = number(L"left");
        settings.top = number(L"top");
        return settings;
    }
    catch (const winrt::hresult_error&)
    {
        return std::unexpected(L"That file is not a settings file.");
    }
}

std::expected<void, std::wstring> Settings::write(const std::filesystem::path& path) const
{
    JsonObject json;
    json.SetNamedValue(L"app", JsonValue::CreateStringValue(appName));
    json.SetNamedValue(L"format", JsonValue::CreateNumberValue(formatVersion));
    json.SetNamedValue(L"checkForUpdates", JsonValue::CreateBooleanValue(checkForUpdates));
    json.SetNamedValue(L"rememberWindow", JsonValue::CreateBooleanValue(rememberWindow));
    if (!page.empty())
        json.SetNamedValue(L"page", JsonValue::CreateStringValue(page));
    if (left && top)
    {
        json.SetNamedValue(L"left", JsonValue::CreateNumberValue(*left));
        json.SetNamedValue(L"top", JsonValue::CreateNumberValue(*top));
    }

    // Write a new file and swap it in, so a crash never leaves half a file.
    std::error_code error;
    std::filesystem::create_directories(path.parent_path(), error);
    const auto draft = path.wstring() + L".new";
    std::ofstream file(draft, std::ios::binary);
    file << winrt::to_string(json.Stringify());
    file.close();
    if (!file || !MoveFileExW(draft.c_str(), path.c_str(), MOVEFILE_REPLACE_EXISTING))
        return std::unexpected(L"Can't save the settings to " + path.wstring() + L".");
    return {};
}

std::expected<void, std::wstring> Settings::save() const
{
    return write(settingsFolder() / L"settings.json");
}
