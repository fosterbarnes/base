# Theming guide

The look the user's apps share: dark, flat, compact and quiet, with purple for anything active. Start from these values and keep only the ones the app needs. A project's own theme files win over this guide.

**Dark only.** Leave the theme picker out until a light palette is ready.

**TODO - Light mode.** Design a light palette and check text, focus, selection and hover contrast before offering Light or System.

Working examples:

- [`base`](https://github.com/fosterbarnes/base/blob/main/starters/wpf/src/starter/theme/colors.xaml): WPF, the smallest.
- [`base`](https://github.com/fosterbarnes/base/blob/main/starters/egui/src/theme/colors.rs): egui, where the controls draw themselves.
- [brownNote](https://github.com/fosterbarnes/brownNote/tree/main/src/brownNote/Theme): WPF, the source of `base`'s theme.
- [musicApp](https://github.com/fosterbarnes/musicApp/blob/main/musicApp/Theme/Colors.xaml): WPF, the most complete set of named colors.
- [badussyBoard](https://github.com/fosterbarnes/badussyBoard/tree/main/badussyBoard/Themes): Avalonia, the clearest flat desktop treatment.
- [RNGesus](https://github.com/fosterbarnes/RNGesus/blob/main/app/src/main/java/com/fosterbarnes/rngesus/Colors.kt): Android, with a base color the user can pick.
- [ghostwriterpp](https://github.com/fosterbarnes/ghostwriterpp/blob/main/src/theme/themerepository.cpp): Qt, an editor that uses cyan or pink accents instead of purple.

## Look

- Build depth with near-black and charcoal surfaces. Reserve pure black for artwork.
- Purple marks action, selection, focus and identity. Don't give other controls their own accent color.
- Square corners or light rounding, up to 10px. Large cards may go to 20px.
- No gradients, glass effects or heavy shadows. Use a border only where spacing and surface color don't already separate things.
- Remove framework decoration that fights this: ripples, grid lines, heavy borders, oversized controls.
- Keyboard focus always stays visible with strong contrast, even when the framework's own focus style is removed.
- Use the platform's default font for the interface, and monospace for code, file names, hotkeys, numbers and technical readouts.
- Use white or purple for controls. Content icons can match their labels, and brand icons can keep their own colors.
- Check contrast against the surface the text sits on. Important text is never dim gray, and color alone never carries a meaning.

## Colors

Define these as named resources, named for what they do (`accentHover`, `textMuted`), not for the screen that uses them.

| Surface | Value |
| --- | --- |
| Deepest surface | `#151515` |
| App background | `#1B1B1B` |
| Lowered panel | `#222222` |
| Panel or control | `#2A2A2A` to `#2D2D2D` |
| Hover | `#404040` |
| Pressed | `#383838` |
| Selected, selected hover | `#505050`, `#585858` |
| Border: subtle, normal, strong | `#3F3F3F`, `#525252`, `#5E5E5E` |

| Purple | Value |
| --- | --- |
| Selected tab or row, main brand fill | `#523E6E` |
| Selection background, dark or pressed accent | `#4D3C64` |
| Buttons, sliders, links, active controls | `#765E98` |
| Accent hover | `#9373C0` |
| Border of a selected item | `#8363B0` |
| Keyboard focus border, light accent text | `#AC98C7` |

| Text | Value |
| --- | --- |
| Primary | `#FFFFFF` |
| Secondary | `#EAEAEA` |
| Tertiary | `#CCCCCC` |
| Details and supporting labels | `#B3B3B3` |
| Muted | `#888888` |
| Disabled | `#666666` |

| Meaning | Value |
| --- | --- |
| Info | `#03A9F4` |
| Success | `#4CAF50` |
| Warning | `#E6C200` |
| Error | `#F44336` |
| Destructive action | `#E81123` |

Neutral controls turn gray on hover. Purple is for what is selected, focused or the main action.

## Complementary colors

Use these accents from the original oc theme sparingly. Keep interaction states purple. A folder can have a gold label and a purple selection background.

| Use | Color |
| --- | --- |
| Root path | `#AC98C7` |
| Tab title | `#D0D0D0` |
| Logo lettering and highlights | `#A89BBA` |
| Logo shading, outline and interior | `#5F566D`, `#3A2D5C`, `#000000` |

For a single folder, use the first pair. In a tree, follow the nesting depth and keep the last pair for deeper levels. Indentation still shows the hierarchy.

| Depth | Folder | Arrow |
| --- | --- | --- |
| 1 | `#F7E9B5` | `#DCCF99` |
| 2 | `#F4E1A0` | `#D5C184` |
| 3 | `#F1D98B` | `#CEB56F` |
| 4 | `#EED076` | `#C7A95A` |
| 5+ | `#EBC861` | `#C09D45` |

For data-heavy views, muted blue `#8DA4E2` and teal `#81C8BE` can distinguish two labeled series.
