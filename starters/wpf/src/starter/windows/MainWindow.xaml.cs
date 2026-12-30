using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Navigation;

using Base.Helpers;
using Microsoft.Win32;

namespace Base.Windows;

public partial class MainWindow : Window
{
    private static readonly TimeSpan _tabTransitionDuration = TimeSpan.FromMilliseconds(180);
    private static readonly string[] _scripts =
    [
        "run.ps1",
        "build.ps1",
        "pack.ps1",
        "check.ps1",
        "bump.ps1",
        "push.ps1",
        "pushRelease.ps1"
    ];

    private readonly string _installPath = AppContext.BaseDirectory.TrimEnd(
        Path.DirectorySeparatorChar,
        Path.AltDirectorySeparatorChar);
    private AppSettings _settings = AppSettings.Load();
    private bool _showingSettings;
    private FrameworkElement? _activePage;
    private int _pageTransition;

    public MainWindow()
    {
        InitializeComponent();
        ScriptList.ItemsSource = _scripts;
        InitializeAboutPage();
        ShowSettings();
        PageTabs.SelectedItem = Tabs.FirstOrDefault(tab => PageName(tab) == _settings.Page) ?? Tabs.First();
        RestorePosition();
        SourceInitialized += (_, _) => WindowsTitleBarTheme.ApplyImmersiveDarkMode(this);
    }

    private void InitializeAboutPage()
    {
        AboutTitleText.Text = $"starter ({GetPlatformLabel()})";
        AboutVersionText.Text = $"v{ReadVersion()}";
        AboutInstallPathText.Text = _installPath;
        AboutSettingsPathText.Text = AppSettings.Folder;
    }

    private static string ReadVersion()
    {
        var path = Path.Combine(AppContext.BaseDirectory, "Version");
        return File.ReadLines(path).First(line => !string.IsNullOrWhiteSpace(line)).Trim().TrimStart('v', 'V');
    }

    private static string GetPlatformLabel() => RuntimeInformation.ProcessArchitecture switch
    {
        Architecture.X64 => "x64",
        Architecture.Arm64 => "ARM64",
        var architecture => architecture.ToString()
    };

    private void MainWindow_Loaded(object sender, RoutedEventArgs e)
    {
        UpdateTabForegrounds(false);
        UpdateTabRowLayout(false);
        ShowPage(false);
        if (_settings.CheckForUpdates)
            _ = CheckForUpdates(false);
    }

    // Scripts

    private void ScriptButton_Click(object sender, RoutedEventArgs e)
    {
        RunScript((string)((Button)sender).Content);
    }

    private void RunScript(string fileName)
    {
        var root = AppContext.BaseDirectory;
        while (Directory.GetParent(root) is { } parent &&
               !File.Exists(Path.Combine(root, "starter.sln")))
            root = parent.FullName;

        var path = Path.Combine(root, "scripts", fileName);
        if (!File.Exists(path))
            throw new FileNotFoundException($"Missing script: {path}", path);

        var startInfo = new ProcessStartInfo
        {
            FileName = "pwsh",
            UseShellExecute = true,
            WorkingDirectory = root
        };
        startInfo.ArgumentList.Add("-NoProfile");
        startInfo.ArgumentList.Add("-NoExit");
        startInfo.ArgumentList.Add("-File");
        startInfo.ArgumentList.Add(path);
        Process.Start(startInfo);
    }

    // Tabs and pages

    private void PageTabs_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        UpdateTabForegrounds(true);
        UpdateTabRowLayout(true);
        if (IsLoaded)
            ShowPage(true);
    }

    private void PageTabs_SizeChanged(object sender, SizeChangedEventArgs e)
    {
        UpdateTabRowLayout(false);
    }

    private void UpdateTabRowLayout(bool animate)
    {
        if (PageTabs.SelectedIndex < 0 || PageTabs.Items.Count == 0)
            return;

        var headerHost = PageTabs.Template.FindName("HeaderHost", PageTabs) as FrameworkElement;
        var dividerLayer = PageTabs.Template.FindName("TabDividers", PageTabs) as Panel;
        var indicator = PageTabs.Template.FindName("SelectedTabIndicator", PageTabs) as Border;
        var transform = PageTabs.Template.FindName("SelectedTabIndicatorTransform", PageTabs) as TranslateTransform;
        if (headerHost is null || dividerLayer is null || indicator is null || transform is null || headerHost.ActualWidth <= 0)
            return;

        var tabCount = PageTabs.Items.Count;
        var tabWidth = headerHost.ActualWidth / tabCount;

        indicator.Width = tabWidth;
        UpdateTabDividers(dividerLayer, tabWidth, tabCount);
        if (animate)
        {
            transform.BeginAnimation(
                TranslateTransform.XProperty,
                new DoubleAnimation(PageTabs.SelectedIndex * tabWidth, _tabTransitionDuration)
                {
                    EasingFunction = new QuadraticEase { EasingMode = EasingMode.EaseInOut }
                },
                HandoffBehavior.SnapshotAndReplace);
        }
        else
        {
            transform.BeginAnimation(TranslateTransform.XProperty, null);
            transform.X = PageTabs.SelectedIndex * tabWidth;
        }
    }

    private static void UpdateTabDividers(Panel dividerLayer, double tabWidth, int tabCount)
    {
        dividerLayer.Children.Clear();
        var inset = (Thickness)dividerLayer.FindResource("TabDividerInset");
        var brush = (Brush)dividerLayer.FindResource("BorderSubtleBrush");
        for (var index = 1; index < tabCount; index++)
        {
            dividerLayer.Children.Add(new Border
            {
                Width = 1,
                HorizontalAlignment = HorizontalAlignment.Left,
                VerticalAlignment = VerticalAlignment.Stretch,
                Margin = new Thickness(tabWidth * index, inset.Top, inset.Right, inset.Bottom),
                Background = brush,
                SnapsToDevicePixels = true,
                IsHitTestVisible = false
            });
        }
    }

    private void ShowPage(bool animate)
    {
        FrameworkElement? nextPage = (PageTabs.SelectedItem as TabItem)?.Tag switch
        {
            "Scripts" => ScriptsPage,
            "Settings" => SettingsPage,
            "About" => AboutPage,
            _ => null
        };
        if (nextPage is null || ReferenceEquals(nextPage, _activePage))
            return;

        var previousPage = _activePage;
        _activePage = nextPage;
        var transition = ++_pageTransition;

        nextPage.BeginAnimation(OpacityProperty, null);
        nextPage.Visibility = Visibility.Visible;
        if (!animate || previousPage is null)
        {
            nextPage.Opacity = 1;
            HideInactivePage(ScriptsPage, nextPage);
            HideInactivePage(SettingsPage, nextPage);
            HideInactivePage(AboutPage, nextPage);
            return;
        }

        // A quick third tab would otherwise leave the first page on screen.
        foreach (var page in new FrameworkElement[] { ScriptsPage, SettingsPage, AboutPage })
        {
            if (page != previousPage)
                HideInactivePage(page, nextPage);
        }
        previousPage.BeginAnimation(OpacityProperty, null);
        previousPage.Visibility = Visibility.Visible;
        previousPage.Opacity = 1;
        nextPage.Opacity = 0;

        var fadeOut = new DoubleAnimation(1, 0, _tabTransitionDuration);
        var fadeIn = new DoubleAnimation(0, 1, _tabTransitionDuration);
        fadeIn.Completed += (_, _) =>
        {
            // A newer tab change owns the pages now.
            if (transition != _pageTransition)
                return;

            previousPage.Visibility = Visibility.Collapsed;
            previousPage.Opacity = 0;
        };
        previousPage.BeginAnimation(OpacityProperty, fadeOut);
        nextPage.BeginAnimation(OpacityProperty, fadeIn);
    }

    private static void HideInactivePage(FrameworkElement page, FrameworkElement activePage)
    {
        if (ReferenceEquals(page, activePage))
            return;

        page.BeginAnimation(OpacityProperty, null);
        page.Opacity = 0;
        page.Visibility = Visibility.Collapsed;
    }

    private IEnumerable<TabItem> Tabs => PageTabs.Items.OfType<TabItem>();

    private static string PageName(TabItem tab) => tab.Tag.ToString()!;

    private void UpdateTabForegrounds(bool animate)
    {
        var selectedColor = ResourceColor("PrimaryTextBrush");
        var unselectedColor = ResourceColor("TertiaryTextBrush");
        foreach (var tab in PageTabs.Items.OfType<TabItem>())
        {
            // Style brushes are frozen; give each tab its own animatable brush.
            if (tab.Foreground is not SolidColorBrush foreground)
                continue;

            var brush = foreground.IsFrozen ? foreground.Clone() : foreground;
            tab.Foreground = brush;
            AnimateColor(brush, tab.IsSelected ? selectedColor : unselectedColor, animate);
        }
    }

    private Color ResourceColor(string key) => ((SolidColorBrush)FindResource(key)).Color;

    private static void AnimateColor(SolidColorBrush brush, Color color, bool animate)
    {
        brush.BeginAnimation(
            SolidColorBrush.ColorProperty,
            animate
                ? new ColorAnimation(color, _tabTransitionDuration)
                {
                    EasingFunction = new QuadraticEase { EasingMode = EasingMode.EaseInOut }
                }
                : null);
        if (!animate)
            brush.Color = color;
    }

    // Settings

    private void ShowSettings()
    {
        _showingSettings = true;
        RememberWindowCheckBox.IsChecked = _settings.RememberWindow;
        CheckForUpdatesCheckBox.IsChecked = _settings.CheckForUpdates;
        _showingSettings = false;
    }

    private bool Save(AppSettings settings)
    {
        _settings = settings;
        try
        {
            settings.Save();
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            SettingsStatusText.Text = $"Can't save the settings. {e.Message}";
            return false;
        }
    }

    // Not Click, which a screen reader doesn't raise when it toggles the box.
    private void SettingCheckBox_Changed(object sender, RoutedEventArgs e)
    {
        if (_showingSettings)
            return;

        SettingsStatusText.Text = "";
        Save(_settings with
        {
            RememberWindow = RememberWindowCheckBox.IsChecked == true,
            CheckForUpdates = CheckForUpdatesCheckBox.IsChecked == true
        });
    }

    private void ImportButton_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new OpenFileDialog { Filter = "Settings (*.json)|*.json" };
        if (dialog.ShowDialog(this) != true)
            return;

        try
        {
            if (!Save(AppSettings.Read(dialog.FileName)))
                return;
            ShowSettings();
            SettingsStatusText.Text = "Settings imported.";
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            SettingsStatusText.Text = error.Message;
        }
    }

    private void ExportButton_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new SaveFileDialog { Filter = "Settings (*.json)|*.json", FileName = "starter-settings.json" };
        if (dialog.ShowDialog(this) != true)
            return;

        try
        {
            _settings.Write(dialog.FileName);
            SettingsStatusText.Text = "Settings exported.";
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            SettingsStatusText.Text = $"Can't export the settings. {error.Message}";
        }
    }

    private void ResetButton_Click(object sender, RoutedEventArgs e)
    {
        var answer = MessageBox.Show(this, "Set everything back to how it was at first?", Title, MessageBoxButton.OKCancel);
        if (answer != MessageBoxResult.OK || !Save(new AppSettings()))
            return;
        ShowSettings();
        SettingsStatusText.Text = "Settings reset.";
    }

    private void RestorePosition()
    {
        if (!_settings.RememberWindow || _settings is not { Left: { } left, Top: { } top })
            return;

        // The screen it was on may be gone. Keep the default position unless the title bar can be reached.
        var screens = new Rect(SystemParameters.VirtualScreenLeft, SystemParameters.VirtualScreenTop,
            SystemParameters.VirtualScreenWidth, SystemParameters.VirtualScreenHeight);
        if (!screens.Contains(new Point(left + Width / 2, top + 10)))
            return;
        Left = left;
        Top = top;
    }

    // Updates

    private async void CheckNowButton_Click(object sender, RoutedEventArgs e) => await CheckForUpdates(true);

    // At startup only a new version is worth a message.
    private async Task CheckForUpdates(bool asked)
    {
        CheckNowButton.IsEnabled = false;
        OpenReleaseButton.Visibility = Visibility.Collapsed;
        UpdateStatusText.Text = asked ? "Checking..." : "";
        try
        {
            var newer = await UpdateCheck.FindNewer(Version.Parse(ReadVersion()));
            if (newer is not null)
            {
                UpdateStatusText.Text = $"Version {newer} is available.";
                OpenReleaseButton.Visibility = Visibility.Visible;
                Title = "starter (update available)";
            }
            else if (asked)
            {
                UpdateStatusText.Text = "This is the latest version.";
            }
        }
        catch (UpdateException error)
        {
            UpdateStatusText.Text = asked ? error.Message : "";
        }
        finally
        {
            CheckNowButton.IsEnabled = true;
        }
    }

    private void OpenReleaseButton_Click(object sender, RoutedEventArgs e) => Open(UpdateCheck.ReleasePage);

    // About

    private void AboutOpenInstallLocation_Click(object sender, RoutedEventArgs e)
    {
        Open(_installPath);
    }

    private void AboutOpenSettingsLocation_Click(object sender, RoutedEventArgs e)
    {
        Directory.CreateDirectory(AppSettings.Folder);
        Open(AppSettings.Folder);
    }

    private static void Open(string path)
    {
        Process.Start(new ProcessStartInfo { FileName = path, UseShellExecute = true });
    }

    private void AboutHyperlink_RequestNavigate(object sender, RequestNavigateEventArgs e)
    {
        Process.Start(new ProcessStartInfo { FileName = e.Uri.AbsoluteUri, UseShellExecute = true });
        e.Handled = true;
    }

    private void Window_Closing(object? sender, System.ComponentModel.CancelEventArgs e)
    {
        // RestoreBounds is the normal size, even when the window is maximized or minimized.
        var place = RestoreBounds;
        Save(_settings with
        {
            Page = PageName((TabItem)PageTabs.SelectedItem),
            Left = _settings.RememberWindow ? place.Left : null,
            Top = _settings.RememberWindow ? place.Top : null
        });
    }
}
