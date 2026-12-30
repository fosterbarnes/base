#pragma once
#include <expected>
#include <optional>
#include <string>

inline constexpr wchar_t releasePage[] = L"https://github.com/fosterbarnes/starter/releases/latest";

// Asks GitHub for the version of the latest release. Downloads and installs nothing.
// Gives the newer version, or nothing when this one is current. The error is a message for the user.
std::expected<std::optional<std::wstring>, std::wstring> findNewer(const std::wstring& current);
