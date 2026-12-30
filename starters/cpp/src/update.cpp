#include "update.h"
#include "settings.h"

#include <array>
#include <memory>
#include <windows.h>
#include <winhttp.h>
#include <winrt/base.h>
#include <winrt/Windows.Data.Json.h>

using Version = std::array<int, 3>;

struct CloseRequest
{
    void operator()(HINTERNET handle) const { WinHttpCloseHandle(handle); }
};
using Handle = std::unique_ptr<void, CloseRequest>;

static std::optional<Version> parseVersion(const std::wstring& text)
{
    Version version{};
    int used = 0;
    if (swscanf_s(text.c_str(), L"%d.%d.%d%n", &version[0], &version[1], &version[2], &used) != 3
        || used != static_cast<int>(text.size()))
        return std::nullopt;
    return version;
}

std::expected<std::optional<std::wstring>, std::wstring> findNewer(const std::wstring& current)
{
    std::wstring url = L"https://api.github.com/repos/fosterbarnes/starter/releases/latest";
#ifdef _DEBUG
    // Lets a test answer in place of GitHub.
    if (const auto test = environmentVariable(L"APP_UPDATE_URL"); !test.empty())
        url = test;
#endif
    const auto unreachable = std::unexpected(L"GitHub could not be reached.");

    URL_COMPONENTS parts{ sizeof(parts) };
    wchar_t host[256];
    wchar_t path[1024];
    parts.lpszHostName = host;
    parts.dwHostNameLength = ARRAYSIZE(host);
    parts.lpszUrlPath = path;
    parts.dwUrlPathLength = ARRAYSIZE(path);
    if (!WinHttpCrackUrl(url.c_str(), 0, 0, &parts))
        return unreachable;

    // GitHub needs a user agent. It says nothing about the user or the PC.
    const Handle session(WinHttpOpen(L"starter", WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY, nullptr, nullptr, 0));
    if (!session)
        return unreachable;
    WinHttpSetTimeouts(session.get(), 10'000, 10'000, 10'000, 10'000);
    const Handle connection(WinHttpConnect(session.get(), host, parts.nPort, 0));
    if (!connection)
        return unreachable;
    const Handle request(WinHttpOpenRequest(connection.get(), L"GET", path, nullptr, nullptr, nullptr,
        parts.nScheme == INTERNET_SCHEME_HTTPS ? WINHTTP_FLAG_SECURE : 0));
    DWORD disabled = WINHTTP_DISABLE_REDIRECTS | WINHTTP_DISABLE_COOKIES;
    if (!request
        || !WinHttpSetOption(request.get(), WINHTTP_OPTION_DISABLE_FEATURE, &disabled, sizeof(disabled))
        || !WinHttpSendRequest(request.get(), L"Accept: application/vnd.github+json", static_cast<DWORD>(-1), nullptr, 0, 0, 0)
        || !WinHttpReceiveResponse(request.get(), nullptr))
        return unreachable;

    DWORD status = 0;
    DWORD size = sizeof(status);
    WinHttpQueryHeaders(request.get(), WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER, nullptr, &status, &size, nullptr);
    if (status == 404)
        return std::unexpected(L"Nothing has been released yet.");
    if (status == 403 || status == 429)
        return std::unexpected(L"GitHub is limiting requests. Try again later.");
    if (status != 200)
        return std::unexpected(L"GitHub answered with error " + std::to_wstring(status) + L".");

    std::string body;
    char buffer[8192];
    DWORD count = 0;
    while (WinHttpReadData(request.get(), buffer, sizeof(buffer), &count) && count && body.size() < 1024 * 1024)
        body.append(buffer, count);

    std::wstring latest;
    try
    {
        const auto release = winrt::Windows::Data::Json::JsonObject::Parse(winrt::to_hstring(body));
        latest = release.GetNamedString(L"tag_name");
    }
    catch (const winrt::hresult_error&)
    {
        return std::unexpected(L"GitHub sent an unexpected answer.");
    }
    if (latest.starts_with(L'v'))
        latest.erase(0, 1);
    const auto version = parseVersion(latest);
    if (!version)
        return std::unexpected(L"The latest release has no version number.");
    if (*version > parseVersion(current))
        return latest;
    return std::nullopt;
}
