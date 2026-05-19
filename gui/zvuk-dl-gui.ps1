# zvuk-dl GUI — WPF-обёртка над zvuk-dl.exe (Apple-style)
# Запуск: двойной клик по ярлыку на рабочем столе

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Xaml
Add-Type -AssemblyName System.Windows.Forms

# Win32 P/Invoke для тёмного title bar (DWM)
if (-not ('ZvukDwm' -as [type])) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class ZvukDwm {
    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);
}
"@
}

# --- Пути ---
$scriptPath   = $PSCommandPath
$scriptDir    = Split-Path -Parent $scriptPath
$parentDir    = Split-Path -Parent $scriptDir

function Find-First($paths) {
    foreach ($p in $paths) { if ($p -and (Test-Path $p)) { return (Resolve-Path $p).Path } }
    return $null
}

# zvuk-dl.exe: рядом со скриптом, в родительской папке (release-zip flatten в наоборот: ps1 в корне)
# или в target\release (для разработки из cloned source)
$exePath = Find-First @(
    (Join-Path $scriptDir "zvuk-dl.exe"),
    (Join-Path $parentDir "zvuk-dl.exe"),
    (Join-Path $parentDir "target\release\zvuk-dl.exe")
)
if (-not $exePath) { $exePath = Join-Path $scriptDir "zvuk-dl.exe" }  # для сообщения об ошибке

# .env: предпочтём рядом со скриптом, иначе в родительской (где обычно лежит у разработчиков)
$envPath = Find-First @(
    (Join-Path $scriptDir ".env"),
    (Join-Path $parentDir ".env")
)
if (-not $envPath) { $envPath = Join-Path $scriptDir ".env" }  # сюда создадим при первом сохранении

$settingsPath = Join-Path $scriptDir "gui-settings.json"

# --- Загрузка токена из .env ---
$token = ""
if (Test-Path $envPath) {
    $line = Get-Content $envPath -Encoding UTF8 | Where-Object { $_ -match '^TOKEN=' } | Select-Object -First 1
    if ($line) { $token = ($line -replace '^TOKEN=','').Trim() }
}

# --- Загрузка настроек ---
$settings = @{
    output_dir  = Join-Path $scriptDir "downloads"
    quality     = "flac"
    parallel    = 4
    embed_cover = $true
}
if (Test-Path $settingsPath) {
    try {
        $loaded = Get-Content $settingsPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($k in @('output_dir','quality','parallel','embed_cover')) {
            if ($null -ne $loaded.$k) { $settings[$k] = $loaded.$k }
        }
    } catch {}
}

# --- XAML ---
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="zvuk-dl" Width="780" Height="840"
        WindowStartupLocation="CenterScreen"
        Background="#FF1C1C1E"
        FontFamily="Segoe UI Variable Text, Segoe UI"
        ResizeMode="CanMinimize"
        SnapsToDevicePixels="True"
        TextOptions.TextFormattingMode="Display"
        TextOptions.TextRenderingMode="ClearType"
        UseLayoutRounding="True">

  <Window.Resources>

    <!-- Apple system colors (dark mode) -->
    <SolidColorBrush x:Key="BgBase"        Color="#FF1C1C1E"/>
    <SolidColorBrush x:Key="BgElevated"    Color="#FF2C2C2E"/>
    <SolidColorBrush x:Key="BgSunken"      Color="#FF1C1C1E"/>
    <SolidColorBrush x:Key="BgControl"     Color="#FF3A3A3C"/>
    <SolidColorBrush x:Key="BgControlHi"   Color="#FF48484A"/>
    <SolidColorBrush x:Key="Separator"     Color="#FF38383A"/>

    <SolidColorBrush x:Key="LabelPrimary"   Color="#FFFFFFFF"/>
    <SolidColorBrush x:Key="LabelSecondary" Color="#FF98989D"/>
    <SolidColorBrush x:Key="LabelTertiary"  Color="#FF636366"/>
    <SolidColorBrush x:Key="LabelQuaternary" Color="#FF48484A"/>

    <SolidColorBrush x:Key="SystemBlue"    Color="#FF0A84FF"/>
    <SolidColorBrush x:Key="SystemBlueHi"  Color="#FF409CFF"/>
    <SolidColorBrush x:Key="SystemBlueLo"  Color="#FF0066D6"/>
    <SolidColorBrush x:Key="SystemGreen"   Color="#FF30D158"/>
    <SolidColorBrush x:Key="SystemRed"     Color="#FFFF453A"/>
    <SolidColorBrush x:Key="SystemGray2"   Color="#FF636366"/>

    <!-- Section header (UPPERCASE) -->
    <Style x:Key="SectionLabel" TargetType="TextBlock">
      <Setter Property="Foreground" Value="{StaticResource LabelSecondary}"/>
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="20,0,0,8"/>
    </Style>

    <!-- Footnote под карточкой -->
    <Style x:Key="Footnote" TargetType="TextBlock">
      <Setter Property="Foreground" Value="{StaticResource LabelTertiary}"/>
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="Margin" Value="20,6,20,0"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
    </Style>

    <!-- Карточка (grouped settings) -->
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="{StaticResource BgElevated}"/>
      <Setter Property="CornerRadius" Value="12"/>
      <Setter Property="Padding" Value="0"/>
      <Setter Property="Margin" Value="0,0,0,0"/>
      <Setter Property="SnapsToDevicePixels" Value="True"/>
    </Style>

    <!-- Разделитель внутри карточки -->
    <Style x:Key="RowSeparator" TargetType="Border">
      <Setter Property="Height" Value="1"/>
      <Setter Property="Background" Value="{StaticResource Separator}"/>
      <Setter Property="Margin" Value="16,0,0,0"/>
    </Style>

    <!-- Поле текстовое (inset, без рамки, на тёмном фоне) -->
    <Style x:Key="AppleTextBox" TargetType="TextBox">
      <Setter Property="Background" Value="{StaticResource BgSunken}"/>
      <Setter Property="Foreground" Value="{StaticResource LabelPrimary}"/>
      <Setter Property="CaretBrush" Value="{StaticResource LabelPrimary}"/>
      <Setter Property="SelectionBrush" Value="{StaticResource SystemBlue}"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Padding" Value="12,10"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontFamily" Value="Cascadia Mono, Consolas"/>
      <Setter Property="VerticalContentAlignment" Value="Center"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="Bd"
                    Background="{TemplateBinding Background}"
                    CornerRadius="8">
              <Border.Effect>
                <DropShadowEffect Color="Black" BlurRadius="0" ShadowDepth="0" Opacity="0"/>
              </Border.Effect>
              <ScrollViewer x:Name="PART_ContentHost"
                            Margin="{TemplateBinding Padding}"
                            VerticalAlignment="{TemplateBinding VerticalContentAlignment}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="Bd" Property="Effect">
                  <Setter.Value>
                    <DropShadowEffect Color="#0A84FF" BlurRadius="6" ShadowDepth="0" Opacity="0.7"/>
                  </Setter.Value>
                </Setter>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- PasswordBox -->
    <Style x:Key="ApplePasswordBox" TargetType="PasswordBox">
      <Setter Property="Background" Value="{StaticResource BgSunken}"/>
      <Setter Property="Foreground" Value="{StaticResource LabelPrimary}"/>
      <Setter Property="CaretBrush" Value="{StaticResource LabelPrimary}"/>
      <Setter Property="SelectionBrush" Value="{StaticResource SystemBlue}"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Padding" Value="12,10"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontFamily" Value="Cascadia Mono, Consolas"/>
      <Setter Property="VerticalContentAlignment" Value="Center"/>
      <Setter Property="PasswordChar" Value="●"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="PasswordBox">
            <Border x:Name="Bd"
                    Background="{TemplateBinding Background}"
                    CornerRadius="8">
              <Border.Effect>
                <DropShadowEffect Color="Black" BlurRadius="0" ShadowDepth="0" Opacity="0"/>
              </Border.Effect>
              <ScrollViewer x:Name="PART_ContentHost"
                            Margin="{TemplateBinding Padding}"
                            VerticalAlignment="{TemplateBinding VerticalContentAlignment}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="Bd" Property="Effect">
                  <Setter.Value>
                    <DropShadowEffect Color="#0A84FF" BlurRadius="6" ShadowDepth="0" Opacity="0.7"/>
                  </Setter.Value>
                </Setter>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Иконка (Segoe Fluent Icons, fallback на MDL2) -->
    <Style x:Key="BtnIcon" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Segoe Fluent Icons, Segoe MDL2 Assets"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
    </Style>

    <!-- Primary rounded-rect (Скачать) -->
    <Style x:Key="PrimaryButton" TargetType="Button">
      <Setter Property="Background" Value="{StaticResource SystemBlue}"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="18,9"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="MinHeight" Value="34"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bd"
                    Background="{TemplateBinding Background}"
                    CornerRadius="7">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"
                                Margin="{TemplateBinding Padding}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="{StaticResource SystemBlueHi}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="{StaticResource SystemBlueLo}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="Bd" Property="Background" Value="{StaticResource BgControl}"/>
                <Setter Property="Foreground" Value="{StaticResource LabelTertiary}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Secondary rounded-rect -->
    <Style x:Key="SecondaryButton" TargetType="Button">
      <Setter Property="Background" Value="{StaticResource BgControl}"/>
      <Setter Property="Foreground" Value="{StaticResource LabelPrimary}"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="Medium"/>
      <Setter Property="Padding" Value="16,9"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="MinHeight" Value="34"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bd"
                    Background="{TemplateBinding Background}"
                    CornerRadius="7">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"
                                Margin="{TemplateBinding Padding}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="{StaticResource BgControlHi}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Foreground" Value="{StaticResource LabelTertiary}"/>
                <Setter TargetName="Bd" Property="Opacity" Value="0.55"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Текст-ссылка (для "Где взять?") -->
    <Style x:Key="LinkButton" TargetType="Button">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Foreground" Value="{StaticResource SystemBlue}"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Padding" Value="6,4"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter Property="Foreground" Value="{StaticResource SystemBlueHi}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- iOS-style toggle switch (CheckBox) -->
    <Style x:Key="iOSToggle" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="Track"
                    Width="44" Height="26"
                    CornerRadius="13"
                    Background="#FF39393D">
              <Grid>
                <Ellipse x:Name="Thumb"
                         Width="22" Height="22"
                         Fill="White"
                         HorizontalAlignment="Left"
                         Margin="2,0,0,0">
                  <Ellipse.Effect>
                    <DropShadowEffect BlurRadius="3" ShadowDepth="1" Opacity="0.35" Color="Black"/>
                  </Ellipse.Effect>
                </Ellipse>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Track" Property="Background" Value="{StaticResource SystemGreen}"/>
                <Setter TargetName="Thumb" Property="HorizontalAlignment" Value="Right"/>
                <Setter TargetName="Thumb" Property="Margin" Value="0,0,2,0"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Track" Property="Opacity" Value="0.92"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Segmented control RadioButton -->
    <Style x:Key="SegmentRadio" TargetType="RadioButton">
      <Setter Property="Foreground" Value="{StaticResource LabelPrimary}"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="FontWeight" Value="Medium"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="MinWidth" Value="80"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="Bd"
                    Background="Transparent"
                    CornerRadius="6"
                    Padding="14,5">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="{StaticResource BgControlHi}"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Slider (Apple-style trough + thumb) -->
    <Style TargetType="Slider">
      <Setter Property="Foreground" Value="{StaticResource SystemBlue}"/>
      <Setter Property="Background" Value="{StaticResource BgControl}"/>
      <Setter Property="Height" Value="22"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Slider">
            <Grid VerticalAlignment="Center" Height="22">
              <Border Height="4" CornerRadius="2" Background="{TemplateBinding Background}" VerticalAlignment="Center"/>
              <Track x:Name="PART_Track" Height="22">
                <Track.DecreaseRepeatButton>
                  <RepeatButton Command="Slider.DecreaseLarge" Opacity="0" Cursor="Hand"/>
                </Track.DecreaseRepeatButton>
                <Track.IncreaseRepeatButton>
                  <RepeatButton Command="Slider.IncreaseLarge" Opacity="0" Cursor="Hand"/>
                </Track.IncreaseRepeatButton>
                <Track.Thumb>
                  <Thumb Width="18" Height="18" Cursor="Hand">
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Ellipse Fill="White">
                          <Ellipse.Effect>
                            <DropShadowEffect BlurRadius="4" ShadowDepth="1" Opacity="0.3" Color="Black"/>
                          </Ellipse.Effect>
                        </Ellipse>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- ScrollBar (тонкий, в стиле macOS) -->
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="8"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track Name="PART_Track" IsDirectionReversed="True">
                <Track.Thumb>
                  <Thumb>
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Border CornerRadius="4" Background="#80636366" Margin="2"/>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Row внутри карточки (label слева, контрол справа) -->
    <Style x:Key="SettingRow" TargetType="Grid">
      <Setter Property="Height" Value="46"/>
    </Style>
    <Style x:Key="SettingRowLabel" TargetType="TextBlock">
      <Setter Property="Foreground" Value="{StaticResource LabelPrimary}"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Margin" Value="16,0,0,0"/>
    </Style>

  </Window.Resources>

  <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
    <Grid Margin="28,24,28,24">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
      </Grid.RowDefinitions>

      <!-- ======= ЗАГОЛОВОК ======= -->
      <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,28">
        <Image x:Name="HeaderIcon" Width="44" Height="44" VerticalAlignment="Center" SnapsToDevicePixels="True">
          <Image.Effect>
            <DropShadowEffect Color="#FF0A84FF" BlurRadius="14" ShadowDepth="0" Opacity="0.35"/>
          </Image.Effect>
        </Image>
        <StackPanel VerticalAlignment="Center" Margin="14,0,0,0">
          <TextBlock Text="zvuk-dl" FontSize="22" FontWeight="Bold"
                     FontFamily="Segoe UI Variable Display, Segoe UI"
                     Foreground="{StaticResource LabelPrimary}"/>
          <TextBlock Text="Музыка с Zvuk.com в FLAC или MP3" FontSize="12"
                     Foreground="{StaticResource LabelSecondary}" Margin="0,2,0,0"/>
        </StackPanel>
      </StackPanel>

      <!-- ======= ТОКЕН ======= -->
      <TextBlock Grid.Row="1" Text="ТОКЕН" Style="{StaticResource SectionLabel}"/>
      <Border Grid.Row="2" Style="{StaticResource Card}" Margin="0,0,0,8">
        <StackPanel>
          <Grid Margin="12,14,12,12">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <Grid Grid.Column="0">
              <PasswordBox x:Name="PwdToken" Style="{StaticResource ApplePasswordBox}"/>
              <TextBox     x:Name="TxtToken" Style="{StaticResource AppleTextBox}" Visibility="Collapsed"/>
            </Grid>
            <CheckBox x:Name="ChkShowToken" Grid.Column="1" Style="{StaticResource iOSToggle}"
                      Margin="14,0,0,0" VerticalAlignment="Center"
                      ToolTip="Показать токен"/>
            <Button x:Name="BtnWhere" Grid.Column="2" Content="Где взять?"
                    Style="{StaticResource LinkButton}" Margin="6,0,4,0"/>
          </Grid>
        </StackPanel>
      </Border>
      <TextBlock Grid.Row="3" Style="{StaticResource Footnote}"
                 Text="Токен из cookie auth на zvuk.com. Сохраняется локально в .env, на серверы не уходит."
                 Margin="20,6,20,20"/>

      <!-- ======= ССЫЛКИ ======= -->
      <TextBlock Grid.Row="4" Text="ССЫЛКИ" Style="{StaticResource SectionLabel}"/>
      <Border Grid.Row="5" Style="{StaticResource Card}" Margin="0,0,0,8">
        <Grid Margin="12,14,12,12">
          <TextBox x:Name="TxtUrls" Style="{StaticResource AppleTextBox}"
                   Height="110" AcceptsReturn="True" TextWrapping="NoWrap"
                   VerticalContentAlignment="Top"
                   VerticalScrollBarVisibility="Auto"
                   HorizontalScrollBarVisibility="Auto"/>
        </Grid>
      </Border>
      <TextBlock Grid.Row="6" Style="{StaticResource Footnote}"
                 Text="По одной ссылке на строку. Поддерживаются треки, релизы, плейлисты, аудиокниги."
                 Margin="20,6,20,20"/>

      <!-- ======= ПАПКА + НАСТРОЙКИ (одна карточка) ======= -->
      <TextBlock Grid.Row="7" Text="ПАРАМЕТРЫ ЗАГРУЗКИ" Style="{StaticResource SectionLabel}"/>
      <Border Grid.Row="8" Style="{StaticResource Card}" Margin="0,0,0,8">
        <StackPanel>

          <!-- Папка -->
          <Grid Style="{StaticResource SettingRow}" Height="56">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="16,0,0,0">
              <TextBlock Text="Папка для сохранения" Foreground="{StaticResource LabelPrimary}" FontSize="13"/>
              <TextBlock x:Name="LblOutPath" Text="..." Foreground="{StaticResource LabelSecondary}"
                         FontSize="11" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
            </StackPanel>
            <Button x:Name="BtnBrowse" Grid.Column="1" Style="{StaticResource SecondaryButton}"
                    Margin="0,0,12,0" VerticalAlignment="Center" Padding="14,8" MinHeight="32">
              <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                <TextBlock Text="&#xE70F;" Style="{StaticResource BtnIcon}" FontSize="13"/>
                <TextBlock Text="Изменить" VerticalAlignment="Center"/>
              </StackPanel>
            </Button>
          </Grid>

          <Border Style="{StaticResource RowSeparator}"/>

          <!-- Качество -->
          <Grid Style="{StaticResource SettingRow}">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBlock Grid.Column="0" Text="Качество" Style="{StaticResource SettingRowLabel}"/>
            <Border Grid.Column="1" Background="{StaticResource BgSunken}" CornerRadius="8"
                    Padding="2" Margin="0,0,12,0" VerticalAlignment="Center">
              <StackPanel Orientation="Horizontal">
                <RadioButton x:Name="RbFlac" Content="FLAC"          GroupName="Quality" Style="{StaticResource SegmentRadio}"/>
                <RadioButton x:Name="RbHigh" Content="MP3-high"      GroupName="Quality" Style="{StaticResource SegmentRadio}"/>
                <RadioButton x:Name="RbMid"  Content="MP3-mid"       GroupName="Quality" Style="{StaticResource SegmentRadio}"/>
              </StackPanel>
            </Border>
          </Grid>

          <Border Style="{StaticResource RowSeparator}"/>

          <!-- Скорость загрузки -->
          <Grid Style="{StaticResource SettingRow}" Height="56">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="16,0,0,0">
              <TextBlock Text="Скорость загрузки" Foreground="{StaticResource LabelPrimary}" FontSize="13"/>
              <TextBlock x:Name="LblSpeedDesc" Text="..." Foreground="{StaticResource LabelSecondary}"
                         FontSize="11" Margin="0,2,0,0"/>
            </StackPanel>
            <Border Grid.Column="1" Background="{StaticResource BgSunken}" CornerRadius="8"
                    Padding="2" Margin="0,0,12,0" VerticalAlignment="Center">
              <StackPanel Orientation="Horizontal">
                <RadioButton x:Name="RbSpeed1" Content="По одному" GroupName="Speed" Style="{StaticResource SegmentRadio}"/>
                <RadioButton x:Name="RbSpeed4" Content="Быстро"    GroupName="Speed" Style="{StaticResource SegmentRadio}"/>
                <RadioButton x:Name="RbSpeed8" Content="Максимум"  GroupName="Speed" Style="{StaticResource SegmentRadio}"/>
              </StackPanel>
            </Border>
          </Grid>

          <Border Style="{StaticResource RowSeparator}"/>

          <!-- Обложка -->
          <Grid Style="{StaticResource SettingRow}">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="16,0,0,0">
              <TextBlock Text="Вшивать обложку в файл" Foreground="{StaticResource LabelPrimary}" FontSize="13"/>
              <TextBlock Text="Отдельный cover.jpg не сохраняется"
                         Foreground="{StaticResource LabelSecondary}" FontSize="11" Margin="0,2,0,0"/>
            </StackPanel>
            <CheckBox x:Name="ChkCover" Grid.Column="1" Style="{StaticResource iOSToggle}"
                      Margin="0,0,16,0" VerticalAlignment="Center"/>
          </Grid>

        </StackPanel>
      </Border>

      <!-- ======= КНОПКИ ДЕЙСТВИЙ ======= -->
      <Grid Grid.Row="9" Margin="0,24,0,18">
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="*"/>
        </Grid.ColumnDefinitions>
        <Button x:Name="BtnDl"   Grid.Column="0" Style="{StaticResource PrimaryButton}"   MinWidth="140">
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock Text="&#xE896;" Style="{StaticResource BtnIcon}"/>
            <TextBlock Text="Скачать" VerticalAlignment="Center"/>
          </StackPanel>
        </Button>
        <Button x:Name="BtnStop" Grid.Column="1" Style="{StaticResource SecondaryButton}" MinWidth="100" Margin="10,0,0,0" IsEnabled="False">
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock Text="&#xE71A;" Style="{StaticResource BtnIcon}"/>
            <TextBlock Text="Стоп" VerticalAlignment="Center"/>
          </StackPanel>
        </Button>
        <Button x:Name="BtnOpen" Grid.Column="2" Style="{StaticResource SecondaryButton}" MinWidth="150" Margin="10,0,0,0">
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock Text="&#xE838;" Style="{StaticResource BtnIcon}"/>
            <TextBlock Text="Открыть папку" VerticalAlignment="Center"/>
          </StackPanel>
        </Button>
        <StackPanel Grid.Column="3" Orientation="Horizontal" VerticalAlignment="Center" Margin="18,0,0,0">
          <Ellipse x:Name="StatusDot" Width="8" Height="8" Fill="{StaticResource LabelTertiary}" VerticalAlignment="Center"/>
          <TextBlock x:Name="LblStatus" Text="Готов"
                     Foreground="{StaticResource LabelSecondary}"
                     FontSize="13" VerticalAlignment="Center" Margin="8,0,0,0"/>
        </StackPanel>
      </Grid>

      <!-- ======= ЛОГ ======= -->
      <StackPanel Grid.Row="10">
      <TextBlock Text="ЛОГ" Style="{StaticResource SectionLabel}"/>
      <Border Style="{StaticResource Card}" Margin="0,0,0,0">
        <TextBox x:Name="TxtLog"
                 Background="Transparent"
                 Foreground="#FFD0D0D5"
                 BorderThickness="0"
                 Padding="14,12"
                 Margin="0"
                 Height="200"
                 FontFamily="Cascadia Mono, Consolas"
                 FontSize="12"
                 IsReadOnly="True"
                 AcceptsReturn="True"
                 TextWrapping="NoWrap"
                 VerticalScrollBarVisibility="Auto"
                 HorizontalScrollBarVisibility="Auto"/>
      </Border>
      </StackPanel>

    </Grid>
  </ScrollViewer>
</Window>
'@

# Загрузка окна
$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

# Тёмный title bar (Win10 2004+ / Win11) — игнорирует системную тему
$window.Add_SourceInitialized({
    try {
        $helper = New-Object System.Windows.Interop.WindowInteropHelper $window
        $hwnd = $helper.Handle
        $val = 1
        # 20 = DWMWA_USE_IMMERSIVE_DARK_MODE (Win10 build 19041+ / Win11)
        $rc = [ZvukDwm]::DwmSetWindowAttribute($hwnd, 20, [ref]$val, 4)
        # Fallback на 19 для более старых билдов Win10
        if ($rc -ne 0) {
            [ZvukDwm]::DwmSetWindowAttribute($hwnd, 19, [ref]$val, 4) | Out-Null
        }
    } catch {}
})

# Иконка окна (taskbar / title bar) — из zvuk-dl.ico, если есть, иначе из exe
$icoPath        = Join-Path $scriptDir "zvuk-dl.ico"
$headerIconPath = Join-Path $scriptDir "zvuk-dl-icon.png"
try {
    $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
    $bmp.BeginInit()
    if (Test-Path $icoPath) {
        $bmp.UriSource = New-Object Uri($icoPath, [UriKind]::Absolute)
    } else {
        $iconStream = New-Object System.IO.MemoryStream
        [System.Drawing.Icon]::ExtractAssociatedIcon($exePath).Save($iconStream)
        $iconStream.Position = 0
        $bmp.StreamSource = $iconStream
    }
    $bmp.CacheOption = "OnLoad"
    $bmp.EndInit()
    $window.Icon = $bmp
} catch {}

# Header icon в шапке окна (заменяет "z")
try {
    if (Test-Path $headerIconPath) {
        $headerIcon = $window.FindName("HeaderIcon")
        $headerBmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $headerBmp.BeginInit()
        $headerBmp.UriSource = New-Object Uri($headerIconPath, [UriKind]::Absolute)
        $headerBmp.CacheOption = "OnLoad"
        $headerBmp.EndInit()
        $headerIcon.Source = $headerBmp
    }
} catch {}

# Привязка контролов
$pwdToken     = $window.FindName("PwdToken")
$txtToken     = $window.FindName("TxtToken")
$chkShowToken = $window.FindName("ChkShowToken")
$btnWhere     = $window.FindName("BtnWhere")
$txtUrls      = $window.FindName("TxtUrls")
$lblOutPath   = $window.FindName("LblOutPath")
$btnBrowse    = $window.FindName("BtnBrowse")
$rbFlac       = $window.FindName("RbFlac")
$rbHigh       = $window.FindName("RbHigh")
$rbMid        = $window.FindName("RbMid")
$rbSpeed1     = $window.FindName("RbSpeed1")
$rbSpeed4     = $window.FindName("RbSpeed4")
$rbSpeed8     = $window.FindName("RbSpeed8")
$lblSpeedDesc = $window.FindName("LblSpeedDesc")
$chkCover     = $window.FindName("ChkCover")
$btnDl        = $window.FindName("BtnDl")
$btnStop      = $window.FindName("BtnStop")
$btnOpen      = $window.FindName("BtnOpen")
$lblStatus    = $window.FindName("LblStatus")
$statusDot    = $window.FindName("StatusDot")
$txtLog       = $window.FindName("TxtLog")

# Скрытое состояние пути (отображаем сокращённо в карточке)
$script:currentOutDir = [string]$settings['output_dir']

function Update-OutPathLabel {
    $p = $script:currentOutDir
    $home2 = $env:USERPROFILE
    if ($p.StartsWith($home2, [System.StringComparison]::OrdinalIgnoreCase)) {
        $p = "~" + $p.Substring($home2.Length)
    }
    $lblOutPath.Text = $p
    $lblOutPath.ToolTip = $script:currentOutDir
}

# Инициализация значений
$pwdToken.Password = $token
Update-OutPathLabel
switch ($settings['quality']) {
    "mp3-high" { $rbHigh.IsChecked = $true }
    "mp3-mid"  { $rbMid.IsChecked  = $true }
    default    { $rbFlac.IsChecked = $true }
}
# Маппим число потоков из старого settings.json на 3 пресета
$p = [int]$settings['parallel']
if     ($p -le 1) { $rbSpeed1.IsChecked = $true }
elseif ($p -le 5) { $rbSpeed4.IsChecked = $true }
else              { $rbSpeed8.IsChecked = $true }
$chkCover.IsChecked = [bool]$settings['embed_cover']

# Текущая скорость → число потоков
function Get-ParallelValue {
    if ($rbSpeed1.IsChecked) { return 1 }
    if ($rbSpeed8.IsChecked) { return 8 }
    return 4
}

# Подпись под "Скорость загрузки" меняется по выбору
function Update-SpeedDesc {
    if ($rbSpeed1.IsChecked) {
        $lblSpeedDesc.Text = "По одному треку — медленнее, но мягче к серверу"
    } elseif ($rbSpeed8.IsChecked) {
        $lblSpeedDesc.Text = "До 8 треков одновременно — максимальная скорость"
    } else {
        $lblSpeedDesc.Text = "До 4 треков одновременно — оптимально"
    }
}
$rbSpeed1.Add_Checked({ Update-SpeedDesc })
$rbSpeed4.Add_Checked({ Update-SpeedDesc })
$rbSpeed8.Add_Checked({ Update-SpeedDesc })
Update-SpeedDesc

# Toggle показа токена
$chkShowToken.Add_Checked({
    $txtToken.Text = $pwdToken.Password
    $pwdToken.Visibility = "Collapsed"
    $txtToken.Visibility = "Visible"
})
$chkShowToken.Add_Unchecked({
    $pwdToken.Password = $txtToken.Text
    $txtToken.Visibility = "Collapsed"
    $pwdToken.Visibility = "Visible"
})

# Где взять токен
$btnWhere.Add_Click({
    $msg = @"
КАК ПОЛУЧИТЬ ТОКЕН ZVUK.COM

1. Открой https://zvuk.com и залогинься.
   (нужна активная платная подписка!)

2. Нажми клавишу F12 — откроются DevTools.

3. Вкладка 'Application' сверху
   (в Firefox это 'Storage').

4. Слева: Cookies → https://zvuk.com

5. Найди строку с именем 'auth' — это и есть
   твой токен (длинная hex-строка ~32 символа).

6. Двойной клик по значению → Ctrl+C →
   вставь его сюда в поле и нажми 'Скачать'.

Токен сохранится локально в файл .env, никуда
кроме самого zvuk.com он не отправляется.
"@
    [System.Windows.MessageBox]::Show($window, $msg, "Где взять токен", "OK", "Information") | Out-Null
})

# Выбор папки
$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    if (Test-Path $script:currentOutDir) { $dlg.SelectedPath = $script:currentOutDir }
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $script:currentOutDir = $dlg.SelectedPath
        Update-OutPathLabel
    }
})

# Открыть папку
$btnOpen.Add_Click({
    if (Test-Path $script:currentOutDir) {
        Start-Process explorer.exe -ArgumentList "`"$($script:currentOutDir)`""
    } else {
        [System.Windows.MessageBox]::Show($window, "Папка не существует:`n$($script:currentOutDir)", "Ошибка", "OK", "Warning") | Out-Null
    }
})

# --- Запуск загрузки ---
$script:proc        = $null
$script:logQueue    = New-Object System.Collections.Concurrent.ConcurrentQueue[string]
$script:eventSubs   = @()
$script:dlStartTime = $null
$script:dlEmbedOn   = $false
$script:dlOutDir    = $null

function Save-Token([string]$tk) {
    "TOKEN=$tk" | Out-File -FilePath $envPath -Encoding utf8 -NoNewline
}

function Save-Settings {
    $s = [ordered]@{
        output_dir  = $script:currentOutDir
        quality     = if ($rbFlac.IsChecked) {"flac"} elseif ($rbHigh.IsChecked) {"mp3-high"} else {"mp3-mid"}
        parallel    = Get-ParallelValue
        embed_cover = [bool]$chkCover.IsChecked
    }
    $s | ConvertTo-Json | Out-File -FilePath $settingsPath -Encoding utf8
}

function Quote-Arg([string]$a) {
    if ($a -match '[\s"]') { return '"' + ($a -replace '"','\"') + '"' }
    return $a
}

# Авто-фикс битого STREAMINFO в FLAC.
# zvuk иногда отдаёт FLAC с min/max block size = 0 (нарушение спеки).
# Строгие плееры (Windows Media Player, авто-магнитолы, Hi-Fi DAC) тогда отказываются играть.
# Перезаписываем поля валидным значением 4096 — общепринятый block size, декодеры всё равно
# берут реальный размер из заголовков фреймов, а min/max в STREAMINFO — справочные.
function Repair-FlacStreaminfo {
    param([string]$dir, [datetime]$since)
    if (-not $dir -or -not (Test-Path $dir)) { return 0 }
    $fixed = 0
    Get-ChildItem -Path $dir -Recurse -Filter "*.flac" -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -ge $since } |
        ForEach-Object {
            try {
                $fs = [System.IO.File]::Open($_.FullName, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite)
                $buf = New-Object byte[] 12
                $n = $fs.Read($buf, 0, 12)
                if ($n -eq 12 -and $buf[0] -eq 0x66 -and $buf[1] -eq 0x4C -and $buf[2] -eq 0x61 -and $buf[3] -eq 0x43) {
                    $min = ([int]$buf[8] -shl 8) -bor [int]$buf[9]
                    $max = ([int]$buf[10] -shl 8) -bor [int]$buf[11]
                    if ($min -eq 0 -or $max -eq 0) {
                        $fs.Position = 8
                        $fs.WriteByte(0x10); $fs.WriteByte(0x00)
                        $fs.WriteByte(0x10); $fs.WriteByte(0x00)
                        $fixed++
                    }
                }
                $fs.Close()
            } catch {}
        }
    return $fixed
}

function Cleanup-Subs {
    foreach ($s in $script:eventSubs) {
        try { Unregister-Event -SourceIdentifier $s.Name -ErrorAction SilentlyContinue } catch {}
        try { Remove-Job $s -Force -ErrorAction SilentlyContinue } catch {}
    }
    $script:eventSubs = @()
}

function Get-CurrentToken {
    if ($chkShowToken.IsChecked) { return $txtToken.Text } else { return $pwdToken.Password }
}

# --- Проверка наличия FLAC до запуска скачивания ---
# Возвращает массив строк "Artist — Title" для треков, у которых на zvuk нет FLAC
function Test-FlacAvailability {
    param([string[]]$urls, [string]$token)

    $trackIds = New-Object System.Collections.ArrayList
    foreach ($u in $urls) {
        if ($u -match 'zvuk\.com/track/(\d+)') {
            [void]$trackIds.Add($matches[1])
        }
    }
    if ($trackIds.Count -eq 0) { return @() }

    $ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36"
    $headers = @{ "x-auth-token" = $token; "User-Agent" = $ua; "Accept" = "application/json" }
    $query = "query checkFlac(`$ids: [ID!]!) { getTracks(ids: `$ids) { id title hasFlac artistNames } }"
    $body = @{
        query         = $query
        operationName = "checkFlac"
        variables     = @{ ids = @($trackIds) }
    } | ConvertTo-Json -Depth 5 -Compress

    try {
        $r = Invoke-RestMethod -Uri "https://zvuk.com/api/v1/graphql" -Method POST `
                -Headers $headers -Body $body -ContentType "application/json" -TimeoutSec 10
        $missing = New-Object System.Collections.ArrayList
        foreach ($t in $r.data.getTracks) {
            if (-not $t.hasFlac) {
                $artist = if ($t.artistNames -and $t.artistNames.Count -gt 0) { $t.artistNames -join ', ' } else { '?' }
                [void]$missing.Add("$artist — $($t.title)")
            }
        }
        return ,$missing.ToArray()
    } catch {
        return @()
    }
}

function Set-Status([string]$text, [string]$kind) {
    $lblStatus.Text = $text
    switch ($kind) {
        "idle"    { $statusDot.Fill = $window.Resources["LabelTertiary"];   $lblStatus.Foreground = $window.Resources["LabelSecondary"] }
        "active"  { $statusDot.Fill = $window.Resources["SystemBlue"];      $lblStatus.Foreground = $window.Resources["SystemBlue"] }
        "success" { $statusDot.Fill = $window.Resources["SystemGreen"];     $lblStatus.Foreground = $window.Resources["SystemGreen"] }
        "error"   { $statusDot.Fill = $window.Resources["SystemRed"];       $lblStatus.Foreground = $window.Resources["SystemRed"] }
    }
}

# Таймер для обновления лога
$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(120)
$timer.Add_Tick({
    $line = $null
    while ($script:logQueue.TryDequeue([ref]$line)) {
        if ($null -ne $line) {
            $txtLog.AppendText("$line`r`n")
            $txtLog.ScrollToEnd()
        }
    }
    if ($script:proc -and $script:proc.HasExited) {
        Start-Sleep -Milliseconds 200
        while ($script:logQueue.TryDequeue([ref]$line)) {
            if ($null -ne $line) {
                $txtLog.AppendText("$line`r`n")
                $txtLog.ScrollToEnd()
            }
        }
        $code = $script:proc.ExitCode
        $timer.Stop()
        $btnDl.IsEnabled   = $true
        $btnStop.IsEnabled = $false
        if ($code -eq 0) {
            # Авто-фикс битого STREAMINFO во всех свежих .flac (zvuk иногда отдаёт min/max=0)
            if ($script:dlOutDir -and (Test-Path $script:dlOutDir)) {
                try {
                    $fixedFlacs = Repair-FlacStreaminfo -dir $script:dlOutDir -since $script:dlStartTime
                    if ($fixedFlacs -gt 0) {
                        $txtLog.AppendText("`r`nИсправлен битый FLAC-заголовок у $fixedFlacs трек(ов) — теперь играют и в строгих плеерах`r`n")
                    }
                } catch {
                    $txtLog.AppendText("`r`nFLAC repair: $($_.Exception.Message)`r`n")
                }
            }
            if ($script:dlEmbedOn -and $script:dlOutDir -and (Test-Path $script:dlOutDir)) {
                try {
                    $deleted = 0
                    Get-ChildItem -Path $script:dlOutDir -Recurse -Filter "cover.jpg" -File -ErrorAction SilentlyContinue |
                        Where-Object { $_.LastWriteTime -ge $script:dlStartTime } |
                        ForEach-Object {
                            Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
                            if (-not (Test-Path $_.FullName)) { $deleted++ }
                        }
                    if ($deleted -gt 0) {
                        $txtLog.AppendText("`r`nУдалены лишние cover.jpg: $deleted шт. (обложка уже вшита в треки)`r`n")
                    }
                } catch {
                    $txtLog.AppendText("`r`nНе удалось почистить cover.jpg: $($_.Exception.Message)`r`n")
                }
            }
            Set-Status "Готово" "success"
            $txtLog.AppendText("`r`n=== ГОТОВО ===`r`n")
        } else {
            Set-Status "Ошибка (код $code)" "error"
            $txtLog.AppendText("`r`n=== ОШИБКА (код $code) ===`r`n")
        }
        $txtLog.ScrollToEnd()
        Cleanup-Subs
        $script:proc.Dispose()
        $script:proc = $null
    }
})

$btnDl.Add_Click({
    $tk = Get-CurrentToken
    if ([string]::IsNullOrWhiteSpace($tk)) {
        [System.Windows.MessageBox]::Show($window, "Сначала введи токен. Нажми 'Где взять?' для инструкции.", "Нужен токен", "OK", "Warning") | Out-Null
        return
    }
    $urls = $txtUrls.Text -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" }
    if ($urls.Count -eq 0) {
        [System.Windows.MessageBox]::Show($window, "Вставь хотя бы одну ссылку на трек/релиз/плейлист.", "Нужна ссылка", "OK", "Warning") | Out-Null
        return
    }
    if (-not (Test-Path $exePath)) {
        [System.Windows.MessageBox]::Show($window, "Не найден zvuk-dl.exe рядом с GUI:`n$exePath", "Ошибка", "OK", "Error") | Out-Null
        return
    }
    if (-not (Test-Path $script:currentOutDir)) {
        try { New-Item -ItemType Directory -Force -Path $script:currentOutDir | Out-Null } catch {
            [System.Windows.MessageBox]::Show($window, "Не удалось создать папку:`n$($script:currentOutDir)`n`n$($_.Exception.Message)", "Ошибка", "OK", "Error") | Out-Null
            return
        }
    }

    Save-Token $tk
    Save-Settings

    # Если выбран FLAC — проверим, что он реально доступен для каждого трека (release/playlist не проверяем)
    if ($rbFlac.IsChecked) {
        $missing = Test-FlacAvailability -urls $urls -token $tk
        if ($missing -and $missing.Count -gt 0) {
            $head = $missing | Select-Object -First 8
            $tail = if ($missing.Count -gt 8) { "`n  • … и ещё $($missing.Count - 8)" } else { "" }
            $list = "  • " + ($head -join "`n  • ") + $tail
            $msg = "На zvuk.com FLAC отсутствует для $($missing.Count) трек(ов):`n`n$list`n`nОни будут скачаны как MP3 (до 320 kbps).`n`nПродолжить?"
            $r = [System.Windows.MessageBox]::Show($window, $msg, "FLAC недоступен", "YesNo", "Warning")
            if ($r -ne [System.Windows.MessageBoxResult]::Yes) {
                Set-Status "Отменено" "idle"
                return
            }
        }
    }

    $quality = if ($rbFlac.IsChecked) {"flac"} elseif ($rbHigh.IsChecked) {"mp3-high"} else {"mp3-mid"}
    $embed   = if ($chkCover.IsChecked) {"true"} else {"false"}
    $argList = @(
        "-o", $script:currentOutDir,
        "--resize-cover=false",
        "--embed-cover=$embed",
        "-q", $quality,
        "-p", [string](Get-ParallelValue)
    ) + $urls

    $txtLog.Clear()
    $txtLog.AppendText("=== ЗАПУСК ===`r`n")
    $txtLog.AppendText("zvuk-dl.exe " + (($argList | ForEach-Object { Quote-Arg $_ }) -join ' ') + "`r`n`r`n")
    Set-Status "Скачиваю..." "active"
    $btnDl.IsEnabled = $false
    $btnStop.IsEnabled = $true

    $script:dlStartTime = (Get-Date).AddSeconds(-2)
    $script:dlEmbedOn   = [bool]$chkCover.IsChecked
    $script:dlOutDir    = $script:currentOutDir

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName  = $exePath
    $psi.Arguments = ($argList | ForEach-Object { Quote-Arg $_ }) -join ' '
    $psi.WorkingDirectory = $scriptDir
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow  = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding  = [System.Text.Encoding]::UTF8
    $psi.EnvironmentVariables["TOKEN"] = $tk

    $script:proc = New-Object System.Diagnostics.Process
    $script:proc.StartInfo = $psi
    $script:proc.EnableRaisingEvents = $true

    $action = {
        if ($EventArgs.Data) { $Event.MessageData.Enqueue($EventArgs.Data) }
    }
    $sub1 = Register-ObjectEvent -InputObject $script:proc -EventName OutputDataReceived -MessageData $script:logQueue -Action $action
    $sub2 = Register-ObjectEvent -InputObject $script:proc -EventName ErrorDataReceived  -MessageData $script:logQueue -Action $action
    $script:eventSubs = @($sub1, $sub2)

    [void]$script:proc.Start()
    $script:proc.BeginOutputReadLine()
    $script:proc.BeginErrorReadLine()
    $timer.Start()
})

$btnStop.Add_Click({
    if ($script:proc -and -not $script:proc.HasExited) {
        try {
            $script:proc.Kill($true)
            $txtLog.AppendText("`r`n=== ОСТАНОВЛЕНО ПОЛЬЗОВАТЕЛЕМ ===`r`n")
        } catch {
            $txtLog.AppendText("`r`nНе удалось остановить: $($_.Exception.Message)`r`n")
        }
    }
})

$window.Add_Closing({
    Cleanup-Subs
    if ($script:proc -and -not $script:proc.HasExited) {
        try { $script:proc.Kill($true) } catch {}
    }
    Save-Settings
})

# --- Первый запуск: предложить создать ярлык на рабочем столе ---
function New-DesktopShortcut {
    try {
        $desktop = [Environment]::GetFolderPath("Desktop")
        $lnkPath = Join-Path $desktop "zvuk-dl.lnk"
        if (Test-Path $lnkPath) { return $true }
        $ws = New-Object -ComObject WScript.Shell
        $lnk = $ws.CreateShortcut($lnkPath)
        $lnk.TargetPath = (Get-Command powershell.exe).Source
        $lnk.Arguments  = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$scriptPath`""
        $lnk.WorkingDirectory = $scriptDir
        $icoPathCandidate = Join-Path $scriptDir "zvuk-dl.ico"
        if (Test-Path $icoPathCandidate) {
            $lnk.IconLocation = "$icoPathCandidate,0"
        }
        $lnk.Description = "Скачивание музыки с zvuk.com"
        $lnk.WindowStyle = 7
        $lnk.Save()
        return $true
    } catch {
        return $false
    }
}

# Если это самый первый запуск (нет gui-settings.json), предложим ярлык
$script:firstRun = -not (Test-Path $settingsPath)
if ($script:firstRun) {
    $window.Add_Loaded({
        if (-not $script:firstRun) { return }
        $script:firstRun = $false
        $r = [System.Windows.MessageBox]::Show(
            $window,
            "Создать ярлык 'zvuk-dl' на рабочем столе?`n`nБудешь запускать одним кликом, без захода в эту папку.",
            "Добро пожаловать",
            "YesNo",
            "Question")
        if ($r -eq [System.Windows.MessageBoxResult]::Yes) {
            $ok = New-DesktopShortcut
            if (-not $ok) {
                [System.Windows.MessageBox]::Show($window, "Не получилось создать ярлык. Можно запускать через zvuk-dl.bat.", "Ошибка", "OK", "Warning") | Out-Null
            }
        }
        Save-Settings
    })
}

[void]$window.ShowDialog()
