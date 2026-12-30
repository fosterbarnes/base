#pragma once
#include <windows.h>

// The colors are from base's theming guide.
namespace theme
{
inline constexpr COLORREF appBackground = RGB(0x1B, 0x1B, 0x1B);
inline constexpr COLORREF surfaceLowered = RGB(0x22, 0x22, 0x22);
inline constexpr COLORREF control = RGB(0x2A, 0x2A, 0x2A);
inline constexpr COLORREF hover = RGB(0x40, 0x40, 0x40);
inline constexpr COLORREF pressed = RGB(0x38, 0x38, 0x38);
inline constexpr COLORREF accentStrong = RGB(0x52, 0x3E, 0x6E);
inline constexpr COLORREF accent = RGB(0x76, 0x5E, 0x98);
inline constexpr COLORREF accentHover = RGB(0x93, 0x73, 0xC0);
inline constexpr COLORREF accentBorder = RGB(0x83, 0x63, 0xB0);
inline constexpr COLORREF borderSubtle = RGB(0x3F, 0x3F, 0x3F);
inline constexpr COLORREF borderStrong = RGB(0x5E, 0x5E, 0x5E);
inline constexpr COLORREF text = RGB(0xFF, 0xFF, 0xFF);
inline constexpr COLORREF textSecondary = RGB(0xD0, 0xD0, 0xD0);
inline constexpr COLORREF textTertiary = RGB(0xCC, 0xCC, 0xCC);
inline constexpr COLORREF disabled = RGB(0x88, 0x88, 0x88);
inline constexpr COLORREF focus = RGB(0xAC, 0x98, 0xC7);
}
