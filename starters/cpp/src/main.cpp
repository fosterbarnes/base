#include "settings.h"
#include "theme.h"
#include "update.h"

#include <algorithm>
#include <memory>
#include <thread>
#include <vector>
#include <windowsx.h>
#include <commctrl.h>
#include <dwmapi.h>
#include <shellapi.h>
#include <shobjidl.h>
#include <winrt/base.h>

enum Page { everyPage = -1, home, settingsPage, about };
enum class Look { words, heading, title, credit, picture, tab, check, push, accentPush, link, creditLink, folder };

enum Id
{
    // The tabs have the numbers of their pages.
    rememberWindow = 10, checkForUpdates, checkNow, openRelease, updateStatus,
    importFile, exportFile, resetAll, settingsStatus,
    openProject, openInstall, openSettings, openAuthor
};

struct Control
{
    HWND window;
    Page page;
    Look look;
};

using UpdateResult = std::expected<std::optional<std::wstring>, std::wstring>;
static constexpr UINT updateFound = WM_APP;
static constexpr const wchar_t* pageNames[] = { L"Home", L"Settings", L"About" };
static constexpr wchar_t appTitle[] = L"starter";

class App
{
public:
    bool open(HINSTANCE module, int show);
    HWND window = nullptr;

private:
    static LRESULT CALLBACK windowProc(HWND window, UINT message, WPARAM wParam, LPARAM lParam);
    LRESULT handle(UINT message, WPARAM wParam, LPARAM lParam);

    HWND add(Page page, Look look, const wchar_t* text, int id = 0);
    void createControls();
    void createFonts();
    void place(int id, int left, int top, int width, int height);
    void place(HWND control, int left, int top, int width, int height);
    void layOut();
    void showPage(int page);
    void paint();
    LRESULT paintButton(const NMCUSTOMDRAW& draw);
    void command(int id);

    void setText(int id, const std::wstring& text) { SetDlgItemTextW(window, id, text.c_str()); layOut(); }
    void showSettings();
    void save();
    void saveWindow();
    std::optional<std::wstring> pickFile(bool saving);
    void importSettings();
    void exportSettings();
    void resetSettings();
    void startUpdateCheck(bool asked);
    void showUpdate(const UpdateResult& result);
    void openPlace(const std::wstring& place);

    int scale(int size) const { return MulDiv(size, dpi, 96); }

    Settings settings = Settings::load();
    std::vector<Control> controls;
    std::vector<HWND> headings;
    HWND homeText = nullptr;
    HWND picture = nullptr;
    HWND aboutText[7]{};
    HFONT fonts[5]{};
    HBRUSH surface = CreateSolidBrush(theme::surfaceLowered);
    int page = home;
    int dpi = 96;
    bool updateAvailable = false;
    bool updateAsked = false;
};

static std::wstring installFolder()
{
    std::wstring path(32768, L'\0');
    path.resize(GetModuleFileNameW(nullptr, path.data(), static_cast<DWORD>(path.size())));
    return std::filesystem::path(path).parent_path();
}

static void fill(HDC dc, const RECT& area, COLORREF color)
{
    SetDCBrushColor(dc, color);
    FillRect(dc, &area, static_cast<HBRUSH>(GetStockObject(DC_BRUSH)));
}

static void box(HDC dc, const RECT& area, COLORREF inside, COLORREF border, int radius)
{
    SelectObject(dc, GetStockObject(DC_BRUSH));
    SelectObject(dc, GetStockObject(DC_PEN));
    SetDCBrushColor(dc, inside);
    SetDCPenColor(dc, border);
    RoundRect(dc, area.left, area.top, area.right, area.bottom, radius * 2, radius * 2);
}

bool App::open(HINSTANCE module, int show)
{
    WNDCLASSEXW windowClass{ sizeof(windowClass) };
    windowClass.lpfnWndProc = windowProc;
    windowClass.hInstance = module;
    windowClass.hIcon = LoadIconW(module, MAKEINTRESOURCEW(1));
    windowClass.hCursor = LoadCursorW(nullptr, IDC_ARROW);
    windowClass.lpszClassName = appTitle;
    if (!RegisterClassExW(&windowClass))
        return false;

    // The screen it was on may be gone. Only use a place where the title bar can be reached.
    POINT place{ CW_USEDEFAULT, CW_USEDEFAULT };
    if (settings.rememberWindow && settings.left && settings.top
        && MonitorFromPoint({ *settings.left + 100, *settings.top + 10 }, MONITOR_DEFAULTTONULL))
        place = { *settings.left, *settings.top };
    if (!CreateWindowExW(WS_EX_CONTROLPARENT, appTitle, appTitle, WS_OVERLAPPEDWINDOW | WS_CLIPCHILDREN,
        place.x, place.y, 520, 480, nullptr, nullptr, module, this))
        return false;

    SetWindowPos(window, nullptr, 0, 0, scale(536), scale(519), SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
    ShowWindow(window, show);
    if (settings.checkForUpdates)
        startUpdateCheck(false);
    return true;
}

LRESULT CALLBACK App::windowProc(HWND window, UINT message, WPARAM wParam, LPARAM lParam)
{
    auto app = reinterpret_cast<App*>(GetWindowLongPtrW(window, GWLP_USERDATA));
    if (message == WM_NCCREATE)
    {
        app = static_cast<App*>(reinterpret_cast<CREATESTRUCTW*>(lParam)->lpCreateParams);
        app->window = window;
        SetWindowLongPtrW(window, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(app));
    }
    return app ? app->handle(message, wParam, lParam) : DefWindowProcW(window, message, wParam, lParam);
}

LRESULT App::handle(UINT message, WPARAM wParam, LPARAM lParam)
{
    switch (message)
    {
    case WM_CREATE:
    {
        const BOOL dark = TRUE;
        DwmSetWindowAttribute(window, DWMWA_USE_IMMERSIVE_DARK_MODE, &dark, sizeof(dark));
        dpi = GetDpiForWindow(window);
        createControls();
        createFonts();
        showSettings();
        for (int index = home; index <= about; ++index)
        {
            if (settings.page == pageNames[index])
                page = index;
        }
        showPage(page);
        return 0;
    }
    case WM_SIZE:
        layOut();
        return 0;
    case WM_DPICHANGED:
    {
        dpi = LOWORD(wParam);
        createFonts();
        const auto& area = *reinterpret_cast<RECT*>(lParam);
        SetWindowPos(window, nullptr, area.left, area.top, area.right - area.left, area.bottom - area.top,
            SWP_NOZORDER | SWP_NOACTIVATE);
        layOut();
        return 0;
    }
    case WM_GETMINMAXINFO:
        reinterpret_cast<MINMAXINFO*>(lParam)->ptMinTrackSize = { scale(436), scale(459) };
        return 0;
    case WM_ERASEBKGND:
        return 1;
    case WM_PAINT:
        paint();
        return 0;
    case WM_CTLCOLORSTATIC:
    case WM_CTLCOLORBTN:
    {
        const auto dc = reinterpret_cast<HDC>(wParam);
        const auto control = reinterpret_cast<HWND>(lParam);
        COLORREF color = theme::textSecondary;
        for (const auto& item : controls)
        {
            if (item.window == control)
                color = item.look == Look::heading ? theme::focus : item.look == Look::title ? theme::text : color;
        }
        SetTextColor(dc, color);
        SetBkColor(dc, theme::surfaceLowered);
        return reinterpret_cast<LRESULT>(surface);
    }
    case WM_NOTIFY:
        if (reinterpret_cast<NMHDR*>(lParam)->code == NM_CUSTOMDRAW)
            return paintButton(*reinterpret_cast<NMCUSTOMDRAW*>(lParam));
        break;
    case WM_COMMAND:
        if (HIWORD(wParam) == BN_CLICKED && lParam)
            command(LOWORD(wParam));
        return 0;
    case updateFound:
        showUpdate(*std::unique_ptr<UpdateResult>(reinterpret_cast<UpdateResult*>(lParam)));
        return 0;
    case WM_CLOSE:
        saveWindow();
        DestroyWindow(window);
        return 0;
    case WM_DESTROY:
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcW(window, message, wParam, lParam);
}

HWND App::add(Page itsPage, Look look, const wchar_t* text, int id)
{
    const bool isText = look <= Look::credit;
    DWORD style = WS_CHILD;
    if (isText)
        style |= SS_NOPREFIX | SS_EDITCONTROL;
    else if (look == Look::picture)
        style |= SS_ICON | SS_REALSIZECONTROL;
    else if (look == Look::tab)
        style |= BS_AUTORADIOBUTTON | BS_PUSHLIKE | (id == home ? WS_GROUP | WS_TABSTOP : 0);
    else
        style |= WS_GROUP | WS_TABSTOP | (look == Look::check ? BS_AUTOCHECKBOX : BS_PUSHBUTTON);

    const HWND control = CreateWindowExW(0, isText || look == Look::picture ? WC_STATICW : WC_BUTTONW, text, style,
        0, 0, 0, 0, window, reinterpret_cast<HMENU>(static_cast<INT_PTR>(id)), GetModuleHandleW(nullptr), nullptr);
    controls.push_back({ control, itsPage, look });
    return control;
}

void App::createControls()
{
    for (int index = home; index <= about; ++index)
        add(everyPage, Look::tab, pageNames[index], index);

    homeText = add(home, Look::words, L"Your app goes here.");

    headings.push_back(add(settingsPage, Look::heading, L"General"));
    add(settingsPage, Look::check, L"Remember the window position", rememberWindow);
    headings.push_back(add(settingsPage, Look::heading, L"Updates"));
    add(settingsPage, Look::check, L"Check for updates at startup", checkForUpdates);
    add(settingsPage, Look::push, L"Check now", checkNow);
    add(settingsPage, Look::accentPush, L"Open release page", openRelease);
    add(settingsPage, Look::words, L"", updateStatus);
    headings.push_back(add(settingsPage, Look::heading, L"Settings file"));
    add(settingsPage, Look::push, L"Import", importFile);
    add(settingsPage, Look::push, L"Export", exportFile);
    add(settingsPage, Look::push, L"Reset", resetAll);
    add(settingsPage, Look::words, L"", settingsStatus);

#ifdef _M_ARM64
    const std::wstring platform = L" (ARM64)";
#else
    const std::wstring platform = L" (x64)";
#endif
    picture = add(about, Look::picture, L"");
    aboutText[0] = add(about, Look::title, (appTitle + platform).c_str());
    aboutText[1] = add(about, Look::words, L"v" APP_VERSION);
    add(about, Look::link, L"github.com/fosterbarnes/starter", openProject);
    aboutText[2] = add(about, Look::words, L"Install:");
    aboutText[3] = add(about, Look::words, installFolder().c_str());
    add(about, Look::folder, L"Open install location", openInstall);
    aboutText[4] = add(about, Look::words, L"Settings:");
    aboutText[5] = add(about, Look::words, settingsFolder().c_str());
    add(about, Look::folder, L"Open settings location", openSettings);
    aboutText[6] = add(about, Look::credit, L"made with <3 by");
    add(about, Look::creditLink, L"fosterbarnes", openAuthor);
}

void App::createFonts()
{
    const auto make = [&](const wchar_t* name, double size, int weight)
    {
        return CreateFontW(-static_cast<int>(size * dpi / 96 + 0.5), 0, 0, 0, weight, 0, 0, 0,
            DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, name);
    };
    for (const auto font : fonts)
        DeleteObject(font);
    fonts[0] = make(L"Segoe UI", 12, FW_NORMAL);
    fonts[1] = make(L"Segoe UI", 12, FW_SEMIBOLD);
    fonts[2] = make(L"Segoe UI", 22, FW_SEMIBOLD);
    fonts[3] = make(L"Consolas", 13.5, FW_SEMIBOLD);
    fonts[4] = make(L"Consolas", 14, FW_NORMAL);
    for (const auto& item : controls)
    {
        int font = 0;
        if (item.look == Look::heading || item.window == aboutText[2] || item.window == aboutText[4]) font = 1;
        if (item.look == Look::title) font = 2;
        if (item.look == Look::tab) font = 3;
        if (item.look == Look::credit || item.look == Look::creditLink) font = 4;
        SetWindowFont(item.window, fonts[font], TRUE);
    }
    const auto icon = static_cast<HICON>(LoadImageW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(1), IMAGE_ICON,
        scale(128), scale(128), 0));
    if (const auto old = reinterpret_cast<HICON>(SendMessageW(picture, STM_SETICON, reinterpret_cast<WPARAM>(icon), 0)))
        DestroyIcon(old);
}

void App::place(HWND control, int left, int top, int width, int height)
{
    SetWindowPos(control, nullptr, scale(left), scale(top), scale(width), scale(height),
        SWP_NOZORDER | SWP_NOACTIVATE);
}

void App::place(int id, int left, int top, int width, int height)
{
    place(GetDlgItem(window, id), left, top, width, height);
}

// Everything here is in 96 DPI pixels.
void App::layOut()
{
    RECT area;
    GetClientRect(window, &area);
    const int width = MulDiv(area.right, 96, dpi);
    const int height = MulDiv(area.bottom, 96, dpi);
    const int tab = (width - 24) / 3;
    for (int index = home; index <= about; ++index)
        place(index, 12 + tab * index, 12, tab, 32);

    place(homeText, width / 2 - 55, height / 2 + 13, 130, 18);

    place(headings[0], 28, 70, 200, 18);
    place(rememberWindow, 28, 90, 260, 28);
    place(headings[1], 28, 134, 200, 18);
    place(checkForUpdates, 28, 154, 260, 28);
    place(checkNow, 28, 184, 92, 28);
    place(openRelease, 128, 184, 125, 28);
    place(updateStatus, 28, 220, width - 56, 18);
    const int file = GetWindowTextLengthW(GetDlgItem(window, updateStatus)) ? 250 : 226;
    place(headings[2], 28, file, 200, 18);
    place(importFile, 28, file + 20, 92, 28);
    place(exportFile, 128, file + 20, 92, 28);
    place(resetAll, 228, file + 20, 92, 28);
    place(settingsStatus, 28, file + 56, width - 56, 34);

    // A long path wraps, and what is under it moves down.
    int lines[2];
    const HDC dc = GetDC(window);
    const auto old = SelectObject(dc, fonts[0]);
    for (int row = 0; row < 2; ++row)
    {
        wchar_t text[MAX_PATH];
        GetWindowTextW(aboutText[3 + row * 2], text, ARRAYSIZE(text));
        RECT size{ 0, 0, scale(width - 300), 0 };
        DrawTextW(dc, text, -1, &size, DT_CALCRECT | DT_WORDBREAK | DT_EDITCONTROL | DT_NOPREFIX);
        lines[row] = std::clamp(MulDiv(size.bottom, 96, dpi) + 1, 18, 50);
    }
    SelectObject(dc, old);
    ReleaseDC(window, dc);

    const int middle = (54 + height - 12) / 2;
    const int top = middle - (140 + lines[0] + lines[1]) / 2;
    place(picture, 28, middle - 64, 128, 128);
    place(aboutText[0], 172, top, width - 200, 30);
    place(aboutText[1], 172, top + 32, 200, 18);
    place(openProject, 172, top + 56, 200, 20);
    int line = top + 86;
    for (int row = 0; row < 2; ++row)
    {
        place(aboutText[2 + row * 2], 172, line, 54, 18);
        place(aboutText[3 + row * 2], 230, line, width - 300, lines[row]);
        place(row ? openSettings : openInstall, width - 58, line + lines[row] / 2 - 13, 26, 26);
        line += lines[row] + 12;
    }
    place(aboutText[6], 172, line + 3, 122, 20);
    place(openAuthor, 296, line + 2, 100, 20);
    InvalidateRect(window, nullptr, FALSE);
}

void App::showPage(int next)
{
    page = next;
    for (int index = home; index <= about; ++index)
        CheckDlgButton(window, index, index == page ? BST_CHECKED : BST_UNCHECKED);
    for (const auto& item : controls)
    {
        const bool hidden = GetDlgCtrlID(item.window) == openRelease && !updateAvailable;
        ShowWindow(item.window, !hidden && (item.page == everyPage || item.page == page) ? SW_SHOWNA : SW_HIDE);
    }
}

void App::paint()
{
    PAINTSTRUCT paint;
    const HDC dc = BeginPaint(window, &paint);
    RECT area;
    GetClientRect(window, &area);
    fill(dc, area, theme::appBackground);
    box(dc, { scale(12), scale(54), area.right - scale(12), area.bottom - scale(12) },
        theme::surfaceLowered, theme::borderSubtle, scale(4));
    EndPaint(window, &paint);
}

// Windows still runs these buttons, so the keyboard and screen readers work. Only the look is ours.
LRESULT App::paintButton(const NMCUSTOMDRAW& draw)
{
    if (draw.dwDrawStage != CDDS_PREPAINT)
        return CDRF_DODEFAULT;
    Look look{};
    for (const auto& item : controls)
    {
        if (item.window == draw.hdr.hwndFrom)
            look = item.look;
    }

    const HDC dc = draw.hdc;
    RECT area = draw.rc;
    const bool hot = draw.uItemState & CDIS_HOT;
    const bool down = draw.uItemState & CDIS_SELECTED;
    const bool checked = Button_GetCheck(draw.hdr.hwndFrom) == BST_CHECKED;
    const bool isLink = look == Look::link || look == Look::creditLink;
    COLORREF color = draw.uItemState & CDIS_DISABLED ? theme::disabled : theme::text;
    UINT align = DT_CENTER;
    wchar_t text[128];
    GetWindowTextW(draw.hdr.hwndFrom, text, ARRAYSIZE(text));
    SetBkMode(dc, TRANSPARENT);
    fill(dc, area, look == Look::tab ? theme::control : theme::surfaceLowered);

    RECT label = area;
    if (look == Look::tab)
    {
        if (checked)
            box(dc, area, theme::accentStrong, theme::accentBorder, scale(3));
        else if (hot)
            fill(dc, area, theme::hover);
        color = checked ? theme::text : theme::textTertiary;
    }
    else if (look == Look::check)
    {
        const int size = scale(18);
        const int top = (area.bottom - size) / 2;
        box(dc, { 0, top, size, top + size }, checked ? theme::accent : hot ? theme::hover : theme::control,
            checked ? theme::accentBorder : theme::borderStrong, 1);
        if (checked)
        {
            const HPEN pen = CreatePen(PS_SOLID, scale(2), theme::text);
            const auto old = SelectObject(dc, pen);
            const POINT mark[]{ { scale(4), top + scale(9) }, { scale(8), top + scale(13) }, { scale(14), top + scale(5) } };
            Polyline(dc, mark, ARRAYSIZE(mark));
            SelectObject(dc, old);
            DeleteObject(pen);
        }
        label.left = scale(26);
        align = DT_LEFT;
    }
    else if (look == Look::push || look == Look::accentPush)
    {
        const bool accent = look == Look::accentPush;
        box(dc, area, accent ? (hot && !down ? theme::accentHover : theme::accent)
            : (down ? theme::pressed : hot ? theme::hover : theme::control), accent ? theme::accent : theme::borderStrong, 1);
    }
    else if (look == Look::folder)
    {
        if (hot || down)
            box(dc, area, down ? theme::pressed : theme::hover, down ? theme::pressed : theme::hover, scale(3));
        const int left = (area.right - scale(18)) / 2;
        const int top = (area.bottom - scale(14)) / 2;
        const POINT shape[]{ { left, top }, { left + scale(7), top }, { left + scale(9), top + scale(2) },
            { left + scale(18), top + scale(2) }, { left + scale(18), top + scale(14) }, { left, top + scale(14) } };
        SetDCBrushColor(dc, theme::textSecondary);
        const auto oldBrush = SelectObject(dc, GetStockObject(DC_BRUSH));
        const auto oldPen = SelectObject(dc, GetStockObject(NULL_PEN));
        Polygon(dc, shape, ARRAYSIZE(shape));
        SelectObject(dc, oldPen);
        SelectObject(dc, oldBrush);
        text[0] = L'\0';
    }
    else if (isLink)
    {
        color = hot ? theme::focus : theme::text;
        align = DT_LEFT;
    }

    const auto oldFont = SelectObject(dc, GetWindowFont(draw.hdr.hwndFrom));
    SetTextColor(dc, color);
    DrawTextW(dc, text, -1, &label, align | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX);
    SelectObject(dc, oldFont);

    if (draw.uItemState & CDIS_FOCUS && !(SendMessageW(draw.hdr.hwndFrom, WM_QUERYUISTATE, 0, 0) & UISF_HIDEFOCUS))
    {
        SetDCBrushColor(dc, theme::focus);
        for (int line = 0; line < scale(2); ++line)
        {
            FrameRect(dc, &area, static_cast<HBRUSH>(GetStockObject(DC_BRUSH)));
            InflateRect(&area, -1, -1);
        }
    }
    return CDRF_SKIPDEFAULT;
}

void App::command(int id)
{
    switch (id)
    {
    case home:
    case settingsPage:
    case about:
        if (id != page)
            showPage(id);
        break;
    case rememberWindow:
    case checkForUpdates:
        settings.rememberWindow = IsDlgButtonChecked(window, rememberWindow) == BST_CHECKED;
        settings.checkForUpdates = IsDlgButtonChecked(window, checkForUpdates) == BST_CHECKED;
        setText(settingsStatus, L"");
        save();
        break;
    case checkNow: startUpdateCheck(true); break;
    case openRelease: openPlace(releasePage); break;
    case importFile: importSettings(); break;
    case exportFile: exportSettings(); break;
    case resetAll: resetSettings(); break;
    case openProject: openPlace(L"https://github.com/fosterbarnes/starter"); break;
    case openAuthor: openPlace(L"https://github.com/fosterbarnes"); break;
    case openInstall: openPlace(installFolder()); break;
    case openSettings:
    {
        std::error_code error;
        std::filesystem::create_directories(settingsFolder(), error);
        openPlace(settingsFolder());
        break;
    }
    }
}

void App::openPlace(const std::wstring& place)
{
    ShellExecuteW(window, L"open", place.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
}

// --- Settings

void App::showSettings()
{
    CheckDlgButton(window, rememberWindow, settings.rememberWindow ? BST_CHECKED : BST_UNCHECKED);
    CheckDlgButton(window, checkForUpdates, settings.checkForUpdates ? BST_CHECKED : BST_UNCHECKED);
}

void App::save()
{
    if (const auto saved = settings.save(); !saved)
        setText(settingsStatus, saved.error());
}

void App::saveWindow()
{
    settings.page = pageNames[page];
    if (!settings.rememberWindow)
        settings.left = settings.top = std::nullopt;
    else if (RECT area; !IsIconic(window) && !IsZoomed(window) && GetWindowRect(window, &area))
    {
        settings.left = area.left;
        settings.top = area.top;
    }
    save();
}

std::optional<std::wstring> App::pickFile(bool saving)
{
    winrt::com_ptr<IFileDialog> dialog;
    if (FAILED(CoCreateInstance(saving ? CLSID_FileSaveDialog : CLSID_FileOpenDialog, nullptr, CLSCTX_INPROC_SERVER,
        IID_PPV_ARGS(dialog.put()))))
        return std::nullopt;
    const COMDLG_FILTERSPEC filter{ L"Settings (*.json)", L"*.json" };
    dialog->SetFileTypes(1, &filter);
    dialog->SetDefaultExtension(L"json");
    if (saving)
        dialog->SetFileName(L"starter-settings.json");

    winrt::com_ptr<IShellItem> item;
    PWSTR path = nullptr;
    if (dialog->Show(window) != S_OK || FAILED(dialog->GetResult(item.put()))
        || FAILED(item->GetDisplayName(SIGDN_FILESYSPATH, &path)))
        return std::nullopt;
    std::wstring result = path;
    CoTaskMemFree(path);
    return result;
}

void App::importSettings()
{
    const auto path = pickFile(false);
    if (!path)
        return;
    const auto imported = Settings::read(*path);
    if (!imported)
        return setText(settingsStatus, imported.error());
    settings = *imported;
    showSettings();
    setText(settingsStatus, L"Settings imported.");
    save();
}

void App::exportSettings()
{
    const auto path = pickFile(true);
    if (!path)
        return;
    const auto exported = settings.write(*path);
    setText(settingsStatus, exported ? L"Settings exported." : exported.error());
}

void App::resetSettings()
{
    if (MessageBoxW(window, L"Set everything back to how it was at first?", appTitle, MB_OKCANCEL) != IDOK)
        return;
    settings = {};
    showSettings();
    setText(settingsStatus, L"Settings reset.");
    save();
}

// --- Updates

void App::startUpdateCheck(bool asked)
{
    updateAsked = asked;
    updateAvailable = false;
    ShowWindow(GetDlgItem(window, openRelease), SW_HIDE);
    EnableWindow(GetDlgItem(window, checkNow), FALSE);
    setText(updateStatus, asked ? L"Checking..." : L"");
    std::thread([window = window]
    {
        winrt::init_apartment();
        auto result = std::make_unique<UpdateResult>(findNewer(APP_VERSION));
        if (PostMessageW(window, updateFound, 0, reinterpret_cast<LPARAM>(result.get())))
            result.release();
    }).detach();
}

// At startup only a new version is worth a message.
void App::showUpdate(const UpdateResult& result)
{
    EnableWindow(GetDlgItem(window, checkNow), TRUE);
    updateAvailable = result && *result;
    if (updateAvailable)
    {
        setText(updateStatus, L"Version " + **result + L" is available.");
        SetWindowTextW(window, (std::wstring(appTitle) + L" (update available)").c_str());
        showPage(page);
    }
    else if (updateAsked)
        setText(updateStatus, result ? L"This is the latest version." : result.error());
}

int WINAPI wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE, _In_ PWSTR, _In_ int show)
{
    winrt::init_apartment(winrt::apartment_type::single_threaded);
    App app;
    if (!app.open(instance, show))
        return 1;

    MSG message;
    while (GetMessageW(&message, nullptr, 0, 0) > 0)
    {
        if (IsDialogMessageW(app.window, &message))
            continue;
        TranslateMessage(&message);
        DispatchMessageW(&message);
    }
    return static_cast<int>(message.wParam);
}
