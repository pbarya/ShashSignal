# Run on Windows 10 or 11 with VLC Desktop installed.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
[xml]$layout = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
 xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 Title="ShashSignal Beta" Width="980" Height="690" MinWidth="620" MinHeight="410"
 Background="#101F23" Foreground="#FAF7EE" WindowStartupLocation="CenterScreen">
 <Grid Margin="24">
  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <TextBlock FontSize="32" FontWeight="SemiBold" Margin="0,0,0,16">ShashSignal Beta</TextBlock>
  <DockPanel Grid.Row="1" Margin="0,0,0,12">
   <ComboBox x:Name="Category" Width="180" FontSize="15" Padding="7" Margin="0,0,10,0"/>
   <TextBox x:Name="Search" FontSize="16" Padding="8" ToolTip="Search stations, languages and cities"/>
  </DockPanel>
  <ListBox x:Name="Channels" Grid.Row="2" Background="#192F34" Foreground="#FAF7EE" BorderThickness="0"
   ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingPanel.IsVirtualizing="True">
   <ListBox.ItemTemplate>
    <DataTemplate>
     <StackPanel Margin="9,6">
      <TextBlock Text="{Binding name}" FontSize="17" FontWeight="SemiBold"/>
      <TextBlock Text="{Binding detail}" FontSize="13" Opacity="0.82"/>
     </StackPanel>
    </DataTemplate>
   </ListBox.ItemTemplate>
  </ListBox>
  <DockPanel Grid.Row="3" Margin="0,14,0,0">
   <Button x:Name="Play" Width="134" Height="36" FontSize="15" Margin="0,0,8,0" Content="Play in VLC"/>
   <Button x:Name="Next" Width="110" Height="36" FontSize="15" Margin="0,0,16,0" Content="Next station"/>
   <TextBlock x:Name="Status" VerticalAlignment="Center" TextWrapping="Wrap" FontSize="14"/>
  </DockPanel>
 </Grid>
</Window>
'@
$reader = New-Object System.Xml.XmlNodeReader $layout
$window = [Windows.Markup.XamlReader]::Load($reader)
$category = $window.FindName('Category')
$search = $window.FindName('Search')
$list = $window.FindName('Channels')
$status = $window.FindName('Status')
$shared = Join-Path (Split-Path $PSScriptRoot -Parent) 'Shared'
$stations = @(Get-Content -LiteralPath (Join-Path $shared 'television.json') -Raw -Encoding UTF8 | ConvertFrom-Json)
$stations += @(Get-Content -LiteralPath (Join-Path $shared 'stations.json') -Raw -Encoding UTF8 | ConvertFrom-Json)
foreach ($s in $stations) {
 $label = if ($s.section) { $s.section } else { $s.group }
 $s | Add-Member NoteProperty detail "$label  |  $($s.languages)"
}
$category.ItemsSource = @('All', 'Live TV', 'National news', 'UP & Uttarakhand', 'Music TV', 'Lucknow', 'Delhi', 'Kanpur', 'Hindi', 'Punjabi', 'Haryanvi music', 'News')
$category.SelectedIndex = 0
function Update-Stations {
 $term = $search.Text.Trim()
 $selected = $category.SelectedItem
 $list.ItemsSource = @($stations | Where-Object {
  ($selected -eq 'All' -or $_.group -eq $selected -or $_.section -eq $selected) -and
  ([string]::IsNullOrEmpty($term) -or "$($_.name) $($_.detail) $($_.region)".IndexOf($term, [StringComparison]::OrdinalIgnoreCase) -ge 0)
 })
 if ($list.Items.Count -gt 0) { $list.SelectedIndex = 0 }
 $status.Text = "$($list.Items.Count) channels"
}
function Start-Station {
 $station = $list.SelectedItem
 if (!$station) { return }
 $address = if ($station.macPlaybackURL) { $station.macPlaybackURL } else { $station.url }
 $parsed = $null
 if (![Uri]::TryCreate($address, [UriKind]::Absolute, [ref]$parsed) -or $parsed.Scheme -notin @('http','https') -or $address -match '[\s"]') {
  $status.Text = 'Invalid stream address.'
  return
 }
 $vlc = @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ } |
  ForEach-Object { Join-Path $_ 'VideoLAN\VLC\vlc.exe' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
 if (!$vlc) {
  $status.Text = 'Install VLC Desktop to play streams. Get it from videolan.org.'
  return
 }
 Start-Process -FilePath $vlc -ArgumentList @('--one-instance', $parsed.AbsoluteUri)
 $status.Text = "Opened $($station.name) in VLC"
}
$category.Add_SelectionChanged({ Update-Stations })
$search.Add_TextChanged({ Update-Stations })
$window.FindName('Play').Add_Click({ Start-Station })
$list.Add_MouseDoubleClick({ Start-Station })
$window.FindName('Next').Add_Click({
 if ($list.Items.Count -gt 0) {
  $list.SelectedIndex = ($list.SelectedIndex + 1) % $list.Items.Count
  $list.ScrollIntoView($list.SelectedItem)
  Start-Station
 }
})
Update-Stations
[void]$window.ShowDialog()
