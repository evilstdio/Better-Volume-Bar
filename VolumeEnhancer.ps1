$AutoHideMs        = 3000    
$VolumePollMs      = 60      
$MediaPollMs       = 700    
$ShowOnTrackChange = $false  
$TrimIntervalMs    = 60000   
                             
$SuppressNativeOsd = $true                                                                                                                      
$Position          = 'Bottom' 
                                                          
$TopMargin         = 12      
$BottomClearance   = 8       
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Xaml
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Runtime.WindowsRuntime


Add-Type -Language CSharp @"
using System;
using System.Runtime.InteropServices;

[Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioEndpointVolume {
    int NotImpl1();
    int NotImpl2();
    int GetChannelCount(out uint c);
    int SetMasterVolumeLevel(float d, ref Guid g);
    int SetMasterVolumeLevelScalar(float level, ref Guid g);
    int GetMasterVolumeLevel(out float d);
    int GetMasterVolumeLevelScalar(out float level);
    int SetChannelVolumeLevel(uint n, float d, ref Guid g);
    int SetChannelVolumeLevelScalar(uint n, float level, ref Guid g);
    int GetChannelVolumeLevel(uint n, out float d);
    int GetChannelVolumeLevelScalar(uint n, out float level);
    int SetMute([MarshalAs(UnmanagedType.Bool)] bool mute, ref Guid g);
    int GetMute([MarshalAs(UnmanagedType.Bool)] out bool mute);
}
[Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice {
    int Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o);
}
[Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator {
    int NotImpl1();
    int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice dev);
}
[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
class MMDeviceEnumeratorComObject { }

public static class AudioVol {
    static IAudioEndpointVolume _c;
    static IAudioEndpointVolume Acquire() {
        var e = (IMMDeviceEnumerator)(new MMDeviceEnumeratorComObject());
        IMMDevice dev; Marshal.ThrowExceptionForHR(e.GetDefaultAudioEndpoint(0, 1, out dev));
        Guid iid = typeof(IAudioEndpointVolume).GUID; object o;
        Marshal.ThrowExceptionForHR(dev.Activate(ref iid, 23, IntPtr.Zero, out o));
        return (IAudioEndpointVolume)o;
    }
    static IAudioEndpointVolume C() { if (_c == null) _c = Acquire(); return _c; }
    public static float GetVolume() { try { float l; C().GetMasterVolumeLevelScalar(out l); return l; } catch { _c = null; float l; C().GetMasterVolumeLevelScalar(out l); return l; } }
    public static bool  GetMute()   { try { bool m; C().GetMute(out m); return m; } catch { _c = null; bool m; C().GetMute(out m); return m; } }
    public static void  SetVolume(float x) { if (x < 0) x = 0; if (x > 1) x = 1; try { Guid g = Guid.Empty; C().SetMasterVolumeLevelScalar(x, ref g); } catch { _c = null; Guid g = Guid.Empty; C().SetMasterVolumeLevelScalar(x, ref g); } }
    public static void  SetMute(bool m)    { try { Guid g = Guid.Empty; C().SetMute(m, ref g); } catch { _c = null; Guid g = Guid.Empty; C().SetMute(m, ref g); } }
    public static void  ToggleMute()       { SetMute(!GetMute()); }
    public static void  StepUp()   { if (GetMute()) SetMute(false); SetVolume(GetVolume() + 0.02f); }
    public static void  StepDown() { if (GetMute()) SetMute(false); SetVolume(GetVolume() - 0.02f); }
}

public static class VolumeHook {
    const int WH_KEYBOARD_LL = 13;
    const int WM_KEYDOWN = 0x100, WM_SYSKEYDOWN = 0x104;
    const int VK_VOLUME_MUTE = 0xAD, VK_VOLUME_DOWN = 0xAE, VK_VOLUME_UP = 0xAF;

    public delegate IntPtr HookProc(int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("user32.dll")] static extern IntPtr SetWindowsHookEx(int id, HookProc cb, IntPtr hMod, uint tid);
    [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr hhk);
    [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("kernel32.dll", CharSet = CharSet.Auto)] static extern IntPtr GetModuleHandle(string name);

    static IntPtr _hook = IntPtr.Zero;
    static HookProc _proc; 
    public static bool Installed { get { return _hook != IntPtr.Zero; } }

    public static void Install() {
        if (_hook != IntPtr.Zero) return;
        _proc = Callback;
        _hook = SetWindowsHookEx(WH_KEYBOARD_LL, _proc, GetModuleHandle(null), 0);
    }
    public static void Uninstall() {
        if (_hook != IntPtr.Zero) { UnhookWindowsHookEx(_hook); _hook = IntPtr.Zero; }
    }
    static IntPtr Callback(int nCode, IntPtr wParam, IntPtr lParam) {
        if (nCode >= 0) {
            int vk = Marshal.ReadInt32(lParam);   // KBDLLHOOKSTRUCT.vkCode
            if (vk == VK_VOLUME_UP || vk == VK_VOLUME_DOWN || vk == VK_VOLUME_MUTE) {
                int msg = wParam.ToInt32();
                if (msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN) {
                    try {
                        if      (vk == VK_VOLUME_UP)   AudioVol.StepUp();
                        else if (vk == VK_VOLUME_DOWN) AudioVol.StepDown();
                        else                           AudioVol.ToggleMute();
                    } catch {}
                }
                return (IntPtr)1; 
            }
        }
        return CallNextHookEx(_hook, nCode, wParam, lParam);
    }
}
"@

Add-Type -Language CSharp @"
using System;
using System.Runtime.InteropServices;
public static class U32 {
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("psapi.dll")]   static extern bool EmptyWorkingSet(IntPtr h);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
    public static void TrimWorkingSet() { EmptyWorkingSet(GetCurrentProcess()); }
}
"@

$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]

function Await($op, [Type]$type) {
    $task = $asTaskGeneric.MakeGenericMethod($type).Invoke($null, @($op))
    $task.Wait(-1) | Out-Null
    $task.Result
}

[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime] | Out-Null
[Windows.Media.Control.GlobalSystemMediaTransportControlsSession,        Windows.Media.Control, ContentType = WindowsRuntime] | Out-Null
[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties, Windows.Media.Control, ContentType = WindowsRuntime] | Out-Null
[Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime] | Out-Null
[Windows.Storage.Streams.IRandomAccessStream,                Windows.Storage.Streams, ContentType = WindowsRuntime] | Out-Null

$script:TManager = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]
$script:TProps   = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties]
$script:TStreamC = [Windows.Storage.Streams.IRandomAccessStreamWithContentType]
$script:AsStreamMethod = [System.IO.WindowsRuntimeStreamExtensions].GetMethod('AsStream', [type[]]@([Windows.Storage.Streams.IRandomAccessStream]))

$script:mgr = Await ($script:TManager::RequestAsync()) ($script:TManager)

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ShowInTaskbar="False" Topmost="True" ResizeMode="NoResize"
        SizeToContent="WidthAndHeight" Opacity="0" Visibility="Collapsed">
  <Window.Resources>
    <Style x:Key="IconBtn" TargetType="Button">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="FontFamily" Value="Segoe Fluent Icons, Segoe MDL2 Assets"/>
      <Setter Property="FontSize" Value="16"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Focusable" Value="False"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="8" Padding="9,7">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#26FFFFFF"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#3CFFFFFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="SeekFill" TargetType="RepeatButton">
      <Setter Property="OverridesDefaultStyle" Value="True"/>
      <Setter Property="IsTabStop" Value="False"/>
      <Setter Property="Focusable" Value="False"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RepeatButton">
            <Border Height="4" CornerRadius="2" Background="#E8FFFFFF" VerticalAlignment="Center"/>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="SeekEmpty" TargetType="RepeatButton">
      <Setter Property="OverridesDefaultStyle" Value="True"/>
      <Setter Property="IsTabStop" Value="False"/>
      <Setter Property="Focusable" Value="False"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RepeatButton">
            <Border Background="Transparent"/>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="SeekSliderStyle" TargetType="Slider">
      <Setter Property="Focusable" Value="False"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Slider">
            <Grid Height="16" VerticalAlignment="Center">
              <Border Height="4" CornerRadius="2" Background="#30FFFFFF" VerticalAlignment="Center"/>
              <Track x:Name="PART_Track">
                <Track.DecreaseRepeatButton>
                  <RepeatButton Command="Slider.DecreaseLarge" Style="{StaticResource SeekFill}"/>
                </Track.DecreaseRepeatButton>
                <Track.IncreaseRepeatButton>
                  <RepeatButton Command="Slider.IncreaseLarge" Style="{StaticResource SeekEmpty}"/>
                </Track.IncreaseRepeatButton>
                <Track.Thumb>
                  <Thumb OverridesDefaultStyle="True">
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Ellipse x:Name="dot" Width="13" Height="13" Fill="White"/>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True">
                            <Setter TargetName="dot" Property="Width" Value="15"/>
                            <Setter TargetName="dot" Property="Height" Value="15"/>
                          </Trigger>
                        </ControlTemplate.Triggers>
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
  </Window.Resources>

  <Border Margin="24" CornerRadius="12" Background="#F02A2A2E" BorderBrush="#22FFFFFF" BorderThickness="1">
    <Border.Effect>
      <DropShadowEffect BlurRadius="24" ShadowDepth="0" Opacity="0.55" Color="#000000"/>
    </Border.Effect>
    <StackPanel Width="328" Margin="16">

      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <Button x:Name="MuteBtn" Grid.Column="0" Style="{StaticResource IconBtn}" FontSize="18" Content="&#xE995;"/>
        <Slider x:Name="VolSlider" Grid.Column="1" Minimum="0" Maximum="1" SmallChange="0.02"
                IsMoveToPointEnabled="True" VerticalAlignment="Center" Margin="6,0,8,0" Focusable="False"/>
        <TextBlock x:Name="PctText" Grid.Column="2" Width="42" TextAlignment="Right"
                   VerticalAlignment="Center" FontSize="14" Foreground="#EEFFFFFF" Text="0%"/>
      </Grid>

      <Border x:Name="Sep" Height="1" Background="#1EFFFFFF" Margin="2,12,2,0" Visibility="Collapsed"/>

      <StackPanel x:Name="MediaPanel" Margin="0,12,0,0" Visibility="Collapsed">
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <Border x:Name="ArtBorder" Grid.Column="0" Width="56" Height="56" CornerRadius="8" Background="#22FFFFFF">
            <TextBlock x:Name="ArtFallback" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets"
                       Text="&#xEC4F;" FontSize="24" Foreground="#99FFFFFF"
                       HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <StackPanel Grid.Column="1" Margin="12,0,0,0" VerticalAlignment="Center">
            <TextBlock x:Name="TitleText"  FontSize="14" FontWeight="SemiBold" Foreground="White"
                       TextTrimming="CharacterEllipsis" Text="Nothing playing"/>
            <TextBlock x:Name="ArtistText" FontSize="12" Foreground="#AAFFFFFF" Margin="0,1,0,0"
                       TextTrimming="CharacterEllipsis" Text=""/>
            <Grid x:Name="ProgressPanel" Margin="0,7,0,0" Visibility="Collapsed">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
              </Grid.ColumnDefinitions>
              <TextBlock x:Name="ElapsedText" Grid.Column="0" Text="0:00" FontSize="11"
                         Foreground="#AAFFFFFF" VerticalAlignment="Center" Width="34" TextAlignment="Right"/>
              <Slider x:Name="SeekSlider" Grid.Column="1" Minimum="0" Maximum="1" Margin="8,0,8,0"
                      VerticalAlignment="Center" IsMoveToPointEnabled="True" Focusable="False"
                      Style="{StaticResource SeekSliderStyle}"/>
              <TextBlock x:Name="TotalText" Grid.Column="2" Text="0:00" FontSize="11"
                         Foreground="#AAFFFFFF" VerticalAlignment="Center" Width="34"/>
            </Grid>
          </StackPanel>
        </Grid>

        <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,10,0,0">
          <Button x:Name="PrevBtn" Style="{StaticResource IconBtn}" Content="&#xE892;"/>
          <Button x:Name="PlayBtn" Style="{StaticResource IconBtn}" FontSize="18" Content="&#xE768;"/>
          <Button x:Name="NextBtn" Style="{StaticResource IconBtn}" Content="&#xE893;"/>
        </StackPanel>
      </StackPanel>

    </StackPanel>
  </Border>
</Window>
'@

$script:win = [Windows.Markup.XamlReader]::Parse($xaml)
$script:win.ShowActivated = $false

$script:muteBtn     = $script:win.FindName('MuteBtn')
$script:slider      = $script:win.FindName('VolSlider')
$script:pctText     = $script:win.FindName('PctText')
$script:sep         = $script:win.FindName('Sep')
$script:mediaPanel  = $script:win.FindName('MediaPanel')
$script:artBorder   = $script:win.FindName('ArtBorder')
$script:artFallback = $script:win.FindName('ArtFallback')
$script:titleText   = $script:win.FindName('TitleText')
$script:artistText  = $script:win.FindName('ArtistText')
$script:prevBtn     = $script:win.FindName('PrevBtn')
$script:playBtn     = $script:win.FindName('PlayBtn')
$script:nextBtn     = $script:win.FindName('NextBtn')
$script:progressPanel = $script:win.FindName('ProgressPanel')
$script:elapsedText   = $script:win.FindName('ElapsedText')
$script:seekSlider    = $script:win.FindName('SeekSlider')
$script:totalText     = $script:win.FindName('TotalText')

$script:artPlaceholder = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromArgb(0x22,0xFF,0xFF,0xFF))

$script:lastPct        = -1
$script:lastMute       = $false
$script:lastTitle      = $null
$script:suppressSlider = $false
$script:mediaFirstRun  = $true
$script:hideRequested  = $false
$script:tlStart        = [TimeSpan]::Zero
$script:tlDur          = [TimeSpan]::Zero
$script:tlPos          = [TimeSpan]::Zero
$script:tlUpdated      = [DateTimeOffset]::Now
$script:tlPlaying      = $false
$script:seeking        = $false

function Position-Window {
    $wa = [System.Windows.SystemParameters]::WorkArea
    $w = $script:win.ActualWidth;  if ($w -le 0) { $w = 392 }
    $h = $script:win.ActualHeight; if ($h -le 0) { $h = 120 }
    $script:win.Left = $wa.Left + (($wa.Width - $w) / 2)
    if ($Position -eq 'Bottom') {
        $script:win.Top = $wa.Bottom - $h - $BottomClearance
    } else {
        $script:win.Top = $wa.Top + $TopMargin
    }
}

function Format-Time([TimeSpan]$t) {
    if ($t.Ticks -lt 0) { $t = [TimeSpan]::Zero }
    if ($t.TotalHours -ge 1) { return ('{0}:{1:00}:{2:00}' -f [int]$t.TotalHours, $t.Minutes, $t.Seconds) }
    return ('{0}:{1:00}' -f [int]$t.Minutes, $t.Seconds)
}

function Update-Progress {
    if ($script:progressPanel.Visibility -ne 'Visible') { return }
    if ($script:seeking) { return }
    if ($script:tlDur.TotalSeconds -le 0) { return }
    $pos = $script:tlPos
    if ($script:tlPlaying) {
        $delta = [DateTimeOffset]::Now - $script:tlUpdated
        if ($delta.TotalSeconds -gt 0 -and $delta.TotalHours -lt 24) { $pos = $pos + $delta }
    }
    if ($pos -lt [TimeSpan]::Zero) { $pos = [TimeSpan]::Zero }
    if ($pos -gt $script:tlDur)    { $pos = $script:tlDur }
    $script:seeking = $true
    $script:seekSlider.Value = $pos.TotalSeconds / $script:tlDur.TotalSeconds
    $script:seeking = $false
    $script:elapsedText.Text = Format-Time $pos
}

function Show-Flyout {
    $script:hideRequested = $false
    $script:win.Visibility = 'Visible'
    Update-Progress
    $script:win.UpdateLayout()
    Position-Window
    $anim = New-Object System.Windows.Media.Animation.DoubleAnimation(1, ([TimeSpan]::FromMilliseconds(120)))
    $script:win.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $anim)
    $script:hideTimer.Stop(); $script:hideTimer.Start()
}

function Start-Hide {
    $script:hideRequested = $true
    $anim = New-Object System.Windows.Media.Animation.DoubleAnimation(0, ([TimeSpan]::FromMilliseconds(250)))
    $anim.Add_Completed({ if ($script:hideRequested) { $script:win.Visibility = 'Collapsed' } })
    $script:win.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $anim)
}

function Set-VolumeGlyph($pct, $muted) {
    if     ($muted)      { $g = 0xE74F }
    elseif ($pct -le 0)  { $g = 0xE992 }
    elseif ($pct -lt 33) { $g = 0xE993 }
    elseif ($pct -lt 66) { $g = 0xE994 }
    else                 { $g = 0xE995 }
    $script:muteBtn.Content = [char]$g
}

function Poll-Volume([bool]$allowShow = $true) {
    $vol  = [AudioVol]::GetVolume()
    $mute = [AudioVol]::GetMute()
    $pct  = [int][math]::Round($vol * 100)
    if ($pct -ne $script:lastPct -or $mute -ne $script:lastMute) {
        $script:lastPct = $pct; $script:lastMute = $mute
        $script:suppressSlider = $true
        $script:slider.Value = $vol
        $script:suppressSlider = $false
        $script:pctText.Text = "$pct%"
        Set-VolumeGlyph $pct $mute
        if ($allowShow) { Show-Flyout }
    }
}

function Get-Thumb($props) {
    try {
        if ($null -eq $props.Thumbnail) { return $null }
        $stream = Await ($props.Thumbnail.OpenReadAsync()) ($script:TStreamC)
        $net    = $script:AsStreamMethod.Invoke($null, @($stream))
        $ms     = New-Object System.IO.MemoryStream
        $net.CopyTo($ms); $ms.Position = 0
        $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.CacheOption  = 'OnLoad'
        $bmp.StreamSource = $ms
        $bmp.EndInit()
        $bmp.Freeze()
        return $bmp
    } catch { return $null }
}

function Refresh-Media {
    $session = $null
    try { $session = $script:mgr.GetCurrentSession() } catch {}
    if ($null -eq $session) {
        $script:sep.Visibility           = 'Collapsed'
        $script:mediaPanel.Visibility    = 'Collapsed'
        $script:progressPanel.Visibility = 'Collapsed'
        $script:tlDur     = [TimeSpan]::Zero
        $script:lastTitle = $null
        return
    }
    try {
        $props = Await ($session.TryGetMediaPropertiesAsync()) ($script:TProps)
        $pb    = $session.GetPlaybackInfo()

        $title  = [string]$props.Title
        $artist = [string]$props.Artist
        if ([string]::IsNullOrWhiteSpace($artist)) {
            $artist = ([string]$session.SourceAppUserModelId) -replace '\.exe$', ''
        }
        $script:titleText.Text  = if ([string]::IsNullOrWhiteSpace($title)) { 'Unknown' } else { $title }
        $script:artistText.Text = $artist

        $isPlaying = ($pb.PlaybackStatus.ToString() -eq 'Playing')
        $script:playBtn.Content = [char]([int]$(if ($isPlaying) { 0xE769 } else { 0xE768 })) 

        $script:sep.Visibility        = 'Visible'
        $script:mediaPanel.Visibility = 'Visible'

        $tl  = $session.GetTimelineProperties()
        $dur = $tl.EndTime - $tl.StartTime
        if ($dur.TotalSeconds -gt 0) {
            $script:tlStart   = $tl.StartTime
            $script:tlDur     = $dur
            $script:tlPos     = $tl.Position - $tl.StartTime
            $script:tlUpdated = $tl.LastUpdatedTime
            $script:tlPlaying = $isPlaying
            $script:seekSlider.IsHitTestVisible = [bool]$pb.Controls.IsPlaybackPositionEnabled
            $script:totalText.Text = Format-Time $dur
            $script:progressPanel.Visibility = 'Visible'
            Update-Progress
        } else {
            $script:tlDur = [TimeSpan]::Zero
            $script:progressPanel.Visibility = 'Collapsed'
        }

        if ($title -ne $script:lastTitle) {
            $bmp = Get-Thumb $props
            if ($bmp) {
                $brush = New-Object System.Windows.Media.ImageBrush $bmp
                $brush.Stretch = 'UniformToFill'
                $script:artBorder.Background = $brush
                $script:artFallback.Visibility = 'Collapsed'
            } else {
                $script:artBorder.Background   = $script:artPlaceholder
                $script:artFallback.Visibility = 'Visible'
            }
            $script:lastTitle = $title
            if ($ShowOnTrackChange -and -not $script:mediaFirstRun -and -not [string]::IsNullOrWhiteSpace($title)) { Show-Flyout }
        }
    } catch {
        $script:sep.Visibility           = 'Collapsed'
        $script:mediaPanel.Visibility    = 'Collapsed'
        $script:progressPanel.Visibility = 'Collapsed'
    }
}

function Invoke-Media($action) {
    try {
        $s = $script:mgr.GetCurrentSession()
        if ($s) { Await (& $action $s) ([bool]) | Out-Null }
    } catch {}
}

$script:muteBtn.Add_Click({ [AudioVol]::ToggleMute(); Poll-Volume $true })

$script:slider.Add_ValueChanged({
    if ($script:suppressSlider) { return }
    [AudioVol]::SetVolume([float]$script:slider.Value)
    $pct = [int][math]::Round($script:slider.Value * 100)
    $script:lastPct = $pct
    $script:pctText.Text = "$pct%"
    Set-VolumeGlyph $pct ([AudioVol]::GetMute())
    $script:hideTimer.Stop(); $script:hideTimer.Start()
})

$script:prevBtn.Add_Click({ Invoke-Media { param($s) $s.TrySkipPreviousAsync() }; Refresh-Media; Show-Flyout })
$script:nextBtn.Add_Click({ Invoke-Media { param($s) $s.TrySkipNextAsync() };     Refresh-Media; Show-Flyout })
$script:playBtn.Add_Click({ Invoke-Media { param($s) $s.TryTogglePlayPauseAsync() }; Refresh-Media; Show-Flyout })

$script:seekSlider.Add_ValueChanged({
    if ($script:tlDur.TotalSeconds -le 0) { return }
    $script:elapsedText.Text = Format-Time ([TimeSpan]::FromSeconds($script:seekSlider.Value * $script:tlDur.TotalSeconds))
})
$script:seekSlider.Add_PreviewMouseLeftButtonDown({
    $script:seeking = $true
    $script:hideTimer.Stop()
})
$script:seekSlider.Add_PreviewMouseLeftButtonUp({
    $frac = [double]$script:seekSlider.Value
    $script:seeking = $false
    $script:hideTimer.Stop(); $script:hideTimer.Start()
    if ($script:tlDur.TotalSeconds -gt 0) {
        $target = $script:tlStart + [TimeSpan]::FromSeconds($frac * $script:tlDur.TotalSeconds)
        $script:tlPos     = $target - $script:tlStart
        $script:tlUpdated = [DateTimeOffset]::Now
        try {
            $s = $script:mgr.GetCurrentSession()
            if ($s) { Await ($s.TryChangePlaybackPositionAsync($target.Ticks)) ([bool]) | Out-Null }
        } catch {}
    }
})

$script:win.Add_MouseEnter({
    $script:hideTimer.Stop(); $script:hideRequested = $false
    $anim = New-Object System.Windows.Media.Animation.DoubleAnimation(1, ([TimeSpan]::FromMilliseconds(80)))
    $script:win.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $anim)
})
$script:win.Add_MouseLeave({ $script:hideTimer.Stop(); $script:hideTimer.Start() })

$script:win.Add_SizeChanged({ if ($script:win.Visibility -eq 'Visible') { Position-Window } })

$script:win.Add_SourceInitialized({
    $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper $script:win).Handle
    $GWL_EXSTYLE = -20; $WS_EX_TOOLWINDOW = 0x80; $WS_EX_NOACTIVATE = 0x08000000
    $ex = [U32]::GetWindowLong($hwnd, $GWL_EXSTYLE)
    [U32]::SetWindowLong($hwnd, $GWL_EXSTYLE, $ex -bor $WS_EX_TOOLWINDOW -bor $WS_EX_NOACTIVATE) | Out-Null
})

$script:hideTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:hideTimer.Interval = [TimeSpan]::FromMilliseconds($AutoHideMs)
$script:hideTimer.Add_Tick({ $script:hideTimer.Stop(); Start-Hide })

$volTimer = New-Object System.Windows.Threading.DispatcherTimer
$volTimer.Interval = [TimeSpan]::FromMilliseconds($VolumePollMs)
$volTimer.Add_Tick({ Poll-Volume $true })

$mediaTimer = New-Object System.Windows.Threading.DispatcherTimer
$mediaTimer.Interval = [TimeSpan]::FromMilliseconds($MediaPollMs)
$mediaTimer.Add_Tick({ Refresh-Media; $script:mediaFirstRun = $false })

$progressTimer = New-Object System.Windows.Threading.DispatcherTimer
$progressTimer.Interval = [TimeSpan]::FromMilliseconds(250)
$progressTimer.Add_Tick({ Update-Progress })

$trimTimer = New-Object System.Windows.Threading.DispatcherTimer
if ($TrimIntervalMs -gt 0) {
    $trimTimer.Interval = [TimeSpan]::FromMilliseconds($TrimIntervalMs)
    $trimTimer.Add_Tick({
        [System.GC]::Collect()
        [System.GC]::WaitForPendingFinalizers()
        [U32]::TrimWorkingSet()
    })
}

$notify = New-Object System.Windows.Forms.NotifyIcon
$notify.Icon    = [System.Drawing.SystemIcons]::Application
$notify.Text    = 'Volume Enhancer'
$notify.Visible = $true

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$miShow = $menu.Items.Add('Show now playing')
$miExit = $menu.Items.Add('Exit')
$miShow.Add_Click({ Poll-Volume $false; Refresh-Media; Show-Flyout })
$miExit.Add_Click({
    $volTimer.Stop(); $mediaTimer.Stop(); $script:hideTimer.Stop(); $progressTimer.Stop(); $trimTimer.Stop()
    [VolumeHook]::Uninstall()
    $notify.Visible = $false; $notify.Dispose()
    [System.Environment]::Exit(0)
})
$notify.ContextMenuStrip = $menu
$notify.Add_MouseClick({ if ($_.Button -eq 'Left') { Poll-Volume $false; Refresh-Media; Show-Flyout } })

$script:lastPct  = [int][math]::Round([AudioVol]::GetVolume() * 100)
$script:lastMute = [AudioVol]::GetMute()
$script:suppressSlider = $true
$script:slider.Value = [AudioVol]::GetVolume()
$script:suppressSlider = $false
$script:pctText.Text = "$($script:lastPct)%"
Set-VolumeGlyph $script:lastPct $script:lastMute
Refresh-Media
$script:mediaFirstRun = $false

if ($SuppressNativeOsd) { [VolumeHook]::Install() }

$volTimer.Start()
$mediaTimer.Start()
$progressTimer.Start()
if ($TrimIntervalMs -gt 0) {
    $trimTimer.Start()
    $script:win.Dispatcher.BeginInvoke([action]{
        [System.GC]::Collect(); [System.GC]::WaitForPendingFinalizers(); [U32]::TrimWorkingSet()
    }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
}

[System.Windows.Threading.Dispatcher]::Run()
