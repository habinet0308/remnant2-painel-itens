# Lone Trainer: painel de itens do Remnant 2. Abra pelo arquivo "Abrir Lone Trainer.cmd".
param([switch]$Teste)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
Add-Type -Namespace Lone -Name Win -MemberDefinition @"
[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int valor, int tam);
[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);
"@

$script:Raiz = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:ArqConfig = Join-Path $Raiz 'config.json'
$script:Utf8 = New-Object Text.UTF8Encoding($false)
$script:NivelMax = 255   # o jogo guarda o nível em 1 byte

# ---------- configuração e jogo ----------
$script:Cfg = [pscustomobject]@{ NivelArma = 250; NivelArmadura = 255; NivelMutador = 10; NivelFragmento = 31; Topo = $true; Pasta = ''; Favoritos = @() }
if (Test-Path -LiteralPath $ArqConfig) {
    try {
        $lido = [IO.File]::ReadAllText($ArqConfig) | ConvertFrom-Json
        foreach ($p in $lido.PSObject.Properties) { if ($Cfg.PSObject.Properties[$p.Name]) { $Cfg.($p.Name) = $p.Value } }
    } catch { }
}
function Save-Config { [IO.File]::WriteAllText($ArqConfig, ($Cfg | ConvertTo-Json), $Utf8) }

function Find-Jogo {
    $bibliotecas = @('C:\Program Files (x86)\Steam')
    try { $bibliotecas += (Get-ItemProperty 'HKCU:\Software\Valve\Steam').SteamPath } catch { }
    foreach ($b in @($bibliotecas)) {
        $vdf = Join-Path $b 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"(.*?)"')) { $bibliotecas += $m.Groups[1].Value.Replace('\\', '\') }
        }
    }
    foreach ($b in $bibliotecas) {
        $w = Join-Path $b 'steamapps\common\Remnant2\Remnant2\Binaries\Win64'
        if (Test-Path -LiteralPath (Join-Path $w 'Mods')) { return $w }
    }
    return ''
}
if (-not $Cfg.Pasta -or -not (Test-Path -LiteralPath $Cfg.Pasta)) { $Cfg.Pasta = Find-Jogo }
$script:PastaInv = if ($Cfg.Pasta) { Join-Path $Cfg.Pasta 'Mods\PainelInventario' } else { '' }
$script:PastaMod = if ($Cfg.Pasta) { Join-Path $Cfg.Pasta 'Mods\PainelDrop' } else { '' }

# ---------- ícones das abas (desenhados em 16x16) ----------
$script:Icones = @{}
$desenhos = @{
    'Meu inventário'         = 'M5,4 V3 C5,1.5 6,1 8,1 C10,1 11,1.5 11,3 V4 C13,4.5 14,6 14,8 V15 H2 V8 C2,6 3,4.5 5,4 Z M6.5,3.8 H9.5 V3 C9.5,2.5 9,2.4 8,2.4 C7,2.4 6.5,2.5 6.5,3 Z M5,9 H11 V12 H5 Z'
    'Favoritos'              = 'M8,1 L10,6 L15,6.3 L11,9.7 L12.4,15 L8,12 L3.6,15 L5,9.7 L1,6.3 L6,6 Z'
    'Tudo'                   = 'M1,1 H7 V7 H1 Z M9,1 H15 V7 H9 Z M1,9 H7 V15 H1 Z M9,9 H15 V15 H9 Z'
    'Armas curtas'           = 'M1,4 H15 V8 H8.5 L7.5,10 H6 L5,14.5 H1.5 L3,8 H1 Z'
    'Armas longas'           = 'M0,6 H16 V8 H11 L10.5,11.5 H8.8 L8.3,8 H6 L4,10 L0,11.5 Z M5,3.8 H9.5 V5 H5 Z'
    'Armas corpo a corpo'    = 'M15,1 L14.5,4 L7.3,11.2 L4.8,8.7 L12,1.5 Z M3.2,8.8 L7.2,12.8 L6,14 L4.7,12.7 L2.5,15 L1,13.5 L3.3,11.3 L2,10 Z'
    'Armaduras'              = 'M8,1 L14,3 V8 C14,12 11,14 8,15 C5,14 2,12 2,8 V3 Z'
    'Arquétipos'             = 'M8,1 A3.2,3.2 0 1 1 7.99,1 Z M2,15 C2,10 5,9 8,9 C11,9 14,10 14,15 Z'
    'Materiais de arquétipo' = 'M8,1 L14,4.5 V11.5 L8,15 L2,11.5 V4.5 Z M8,5 L5.3,6.6 V9.6 L8,11.2 L10.7,9.6 V6.6 Z'
    'Anéis'                  = 'M8,5.6 A4.7,4.7 0 1 1 7.99,5.6 Z M8,7.6 A2.7,2.7 0 1 1 7.99,7.6 Z M6,0.8 H10 L11,2.6 L8,5 L5,2.6 Z'
    'Amuletos'               = 'M2,1 L8,7.6 L14,1 H12.2 L8,5.6 L3.8,1 Z M8,8.4 L11,11.4 L8,15 L5,11.4 Z'
    'Relíquias'              = 'M8,14.5 L2,8.5 C-0.5,5.5 2,1.5 5,2 C6.5,2.2 7.5,3.2 8,4.2 C8.5,3.2 9.5,2.2 11,2 C14,1.5 16.5,5.5 14,8.5 Z'
    'Fragmentos'             = 'M8,1 L13,6 L8,15 L3,6 Z'
    'Mutadores'              = 'M9,1 L3,9 H7 L6,15 L13,6 H8.5 Z'
    'Características'        = 'M8,1 L14,7 H10.5 V15 H5.5 V7 H2 Z'
    'Materiais'              = 'M8,1 L15,4.5 L8,8 L1,4.5 Z M1,6 L7.3,9.2 V15 L1,12 Z M15,6 L8.7,9.2 V15 L15,12 Z'
    'Consumíveis'            = 'M6,1 H10 V2.5 H9.3 V6 L13.5,13 C14,14.2 13.3,15 12.3,15 H3.7 C2.7,15 2,14.2 2.5,13 L6.7,6 V2.5 H6 Z'
    'Munição'                = 'M2.5,6 C2.5,3 4,1 4.5,1 C5,1 6.5,3 6.5,6 V15 H2.5 Z M9.5,6 C9.5,3 11,1 11.5,1 C12,1 13.5,3 13.5,6 V15 H9.5 Z'
    'Missão'                 = 'M3,1 H4.5 V2 H13.5 L11,5 L13.5,8 H4.5 V15 H3 Z'
}
foreach ($k in $desenhos.Keys) { $g = [Windows.Media.Geometry]::Parse($desenhos[$k]); $g.Freeze(); $Icones[$k] = $g }

# ---------- catálogo ----------
# Minúsculas e sem acento, para "critico" e "crítico" darem o mesmo resultado.
function ConvertTo-Busca([string]$texto) {
    $sb = New-Object Text.StringBuilder
    foreach ($ch in $texto.ToLowerInvariant().Normalize('FormD').ToCharArray()) {
        if ([Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch) -ne 'NonSpacingMark') { [void]$sb.Append($ch) }
    }
    return $sb.ToString()
}
$script:Descricoes = @{}
$arqDesc = Join-Path $Raiz 'descricoes.txt'
if (Test-Path -LiteralPath $arqDesc) {
    foreach ($l in [IO.File]::ReadAllLines($arqDesc, [Text.Encoding]::UTF8)) { $p = $l.Split('|', 2); if ($p.Count -eq 2) { $Descricoes[$p[0]] = $p[1] } }
}
# Termos do jogo em inglês também acham as descrições.
$script:Sinonimos = [ordered]@{ 'CELERIDADE' = 'haste'; 'BALUARTE' = 'bulwark'; 'escudo' = 'shield'; 'EXPOST' = 'exposed'; 'SANGR' = 'bleeding'; 'roubo de vida' = 'lifesteal'; 'LENTIDÃO' = 'slow'; 'Esquiva perfeita' = 'perfect dodge'; 'vida cinza' = 'grey health' }

$script:Favs = New-Object 'Collections.Generic.HashSet[string]'
foreach ($f in $Cfg.Favoritos) { [void]$Favs.Add($f) }
$script:Itens = foreach ($i in (Import-Csv -LiteralPath (Join-Path $Raiz 'itens.csv') -Delimiter ';' -Encoding UTF8)) {
    $desc = "$($Descricoes[($i.Classe -split '\.')[-1] -replace '_C$', '' -replace '^Relic_Consumable_', 'Relic_'])"
    $extra = @($Sinonimos.Keys | Where-Object { $desc.Contains($_) } | ForEach-Object { $Sinonimos[$_] }) -join ' '
    [pscustomobject]@{
        Nome = $i.Nome; Categoria = $i.Categoria; Origem = $i.Origem; Classe = $i.Classe
        Descricao = $desc; VisDesc = $(if ($desc) { 'Visible' } else { 'Collapsed' })
        Detalhe = "$($i.Categoria)  ·  $($i.Origem)$(if ($i.NomeJogo) { "  ·  $($i.NomeJogo)" })"
        BuscaNome = ConvertTo-Busca "$($i.Nome) $($i.NomeJogo)"
        Busca = ConvertTo-Busca "$($i.Nome) $($i.NomeJogo) $($i.Categoria) $($i.Origem) $($i.Classe) $desc $extra"
        Icone = $Icones[$i.Categoria]
        Estrela = $(if ($Favs.Contains($i.Classe)) { [string][char]0x2605 } else { [string][char]0x2606 })
        TextoBotao = 'Dropar'; CorBotao = '#B51F43'
        VisEstrela = 'Visible'; Pode = $true
    }
}

$script:PorClasse = @{}
foreach ($i in $Itens) { $PorClasse[($i.Classe -split '\.')[-1].ToLowerInvariant()] = $i }

# ---------- janela ----------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Lone Trainer" Width="1000" Height="760" MinWidth="760" MinHeight="520"
        Background="#100F14" Foreground="#FAF7F8" FontFamily="Segoe UI" FontSize="13" UseLayoutRounding="True">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="#FAF7F8"/><Setter Property="Background" Value="#33232C"/>
      <Setter Property="Padding" Value="14,7"/><Setter Property="Cursor" Value="Hand"/><Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}" BorderThickness="1" BorderBrush="Transparent">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#F44463"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#FAF7F8"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.7"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#19171F"/><Setter Property="Foreground" Value="#FAF7F8"/>
      <Setter Property="CaretBrush" Value="#F44463"/><Setter Property="SelectionBrush" Value="#B51F43"/>
      <Setter Property="Padding" Value="8,6"/><Setter Property="VerticalContentAlignment" Value="Center"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TextBox">
        <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="#4A3540" BorderThickness="1" CornerRadius="7">
          <ScrollViewer x:Name="PART_ContentHost" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#F44463"/></Trigger></ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Polegar" TargetType="Thumb">
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Thumb">
        <Border x:Name="b" Background="#4A3540" CornerRadius="4" Margin="2,0"/>
        <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#B51F43"/></Trigger></ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Trilho" TargetType="RepeatButton">
      <Setter Property="Focusable" Value="False"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RepeatButton"><Border Background="Transparent"/></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="12"/><Setter Property="MinWidth" Value="12"/><Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar">
        <Track x:Name="PART_Track" IsDirectionReversed="True">
          <Track.DecreaseRepeatButton><RepeatButton Style="{StaticResource Trilho}" Command="ScrollBar.PageUpCommand"/></Track.DecreaseRepeatButton>
          <Track.IncreaseRepeatButton><RepeatButton Style="{StaticResource Trilho}" Command="ScrollBar.PageDownCommand"/></Track.IncreaseRepeatButton>
          <Track.Thumb><Thumb Style="{StaticResource Polegar}" MinHeight="36"/></Track.Thumb>
        </Track>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="LinhaMenu" TargetType="ListBoxItem">
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Foreground" Value="#D6C9CF"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem">
        <Border x:Name="b" Background="Transparent" CornerRadius="7" Padding="10,6" Margin="0,0.5"><ContentPresenter/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#33232C"/></Trigger>
          <Trigger Property="IsSelected" Value="True"><Setter TargetName="b" Property="Background" Value="#682138"/><Setter Property="Foreground" Value="#FAF7F8"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="LinhaItem" TargetType="ListBoxItem">
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Foreground" Value="#FAF7F8"/><Setter Property="Focusable" Value="False"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem">
        <Border x:Name="b" Background="#19171F" BorderBrush="#19171F" BorderThickness="1" CornerRadius="9" Padding="12,10" Margin="0,0,6,6"><ContentPresenter/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#682138"/></Trigger></ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox"><StackPanel Orientation="Horizontal" Background="Transparent">
        <Border x:Name="c" Width="17" Height="17" CornerRadius="4" Background="#19171F" BorderBrush="#7A5A68" BorderThickness="1"><Path x:Name="v" Data="M3,7.5 L6.2,10.7 L12,4.5" Stroke="#FAF7F8" StrokeThickness="2" Visibility="Collapsed"/></Border>
        <ContentPresenter Margin="9,0,0,0" VerticalAlignment="Center"/></StackPanel>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="c" Property="BorderBrush" Value="#F44463"/></Trigger>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="c" Property="Background" Value="#B51F43"/><Setter TargetName="v" Property="Visibility" Value="Visible"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Rotulo" TargetType="TextBlock"><Setter Property="Foreground" Value="#B9A9B2"/><Setter Property="VerticalAlignment" Value="Center"/><Setter Property="Margin" Value="0,0,8,0"/></Style>
  </Window.Resources>
  <Grid>
    <DockPanel>
      <Border DockPanel.Dock="Left" Width="236" Background="#1A141C">
        <DockPanel Margin="14,18,8,14">
          <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="6,0,0,18">
            <Viewbox Width="46" Height="46"><Canvas Width="1024" Height="1024"><Path Fill="#F44463" Data="F0 M39,79 L335,236 L512,177 L689,236 L985,79 L867,531 L512,945 L157,531 Z M178,316 L453,512 L315,492 Z M846,316 L709,492 L571,512 Z M413,650 L610,650 L512,768 Z"/></Canvas></Viewbox>
            <StackPanel Margin="12,0,0,0" VerticalAlignment="Center">
              <TextBlock Text="L O N E" FontSize="22" FontWeight="Bold"/>
              <TextBlock Text="T R A I N E R" FontSize="11" Foreground="#C48A9C" Margin="1,0,0,0"/>
            </StackPanel>
          </StackPanel>
          <CheckBox x:Name="Topo" DockPanel.Dock="Bottom" Content="Sempre no topo" Foreground="#D6C9CF" Margin="10,12,0,0" VerticalContentAlignment="Center" Cursor="Hand"/>
          <ListBox x:Name="Categorias" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource LinhaMenu}" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
            <ListBox.ItemTemplate><DataTemplate><DockPanel>
              <TextBlock DockPanel.Dock="Right" Text="{Binding Qtd}" Foreground="#A08E98" FontSize="11.5" VerticalAlignment="Center"/>
              <Viewbox Width="16" Height="16" Margin="0,0,11,0"><Canvas Width="16" Height="16"><Path Data="{Binding Icone}" Fill="#F44463"/></Canvas></Viewbox>
              <TextBlock Text="{Binding Nome}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
            </DockPanel></DataTemplate></ListBox.ItemTemplate>
          </ListBox>
        </DockPanel>
      </Border>
      <DockPanel Margin="22,18,14,14">
        <DockPanel DockPanel.Dock="Top" Margin="0,0,8,14">
          <Button x:Name="Instalar" DockPanel.Dock="Right" Content="Instalar no jogo" Background="#B51F43" Margin="12,0,0,0"/>
          <Border Background="#19171F" CornerRadius="14" Padding="13,6" HorizontalAlignment="Left"><DockPanel>
            <Ellipse x:Name="Luz" Width="10" Height="10" Fill="#F44463" Margin="0,0,9,0"/>
            <TextBlock x:Name="Estado" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Text="Verificando..."/>
          </DockPanel></Border>
        </DockPanel>
        <Grid DockPanel.Dock="Top" Margin="0,0,8,16">
          <TextBox x:Name="Busca" FontSize="15" Padding="14,10,44,10"/>
          <TextBlock x:Name="Dica" Text="Busque pelo nome em inglês ou pelo efeito: regenera vida" FontSize="15" Foreground="#A08E98" Margin="18,0,44,0" VerticalAlignment="Center" IsHitTestVisible="False" TextTrimming="CharacterEllipsis"/>
          <Button x:Name="Limpar" Content="✕" Background="Transparent" HorizontalAlignment="Right" Padding="9,5" Margin="0,0,6,0" ToolTip="Limpar busca" Visibility="Collapsed"/>
        </Grid>
        <DockPanel DockPanel.Dock="Top" Margin="0,0,8,12">
          <Button x:Name="Todos" DockPanel.Dock="Right" Content="Dropar todos"/>
          <Button x:Name="Atualizar" DockPanel.Dock="Right" Content="Atualizar" Visibility="Collapsed"/>
          <StackPanel Orientation="Horizontal"><TextBlock x:Name="Titulo" FontSize="21" FontWeight="SemiBold" VerticalAlignment="Center"/><TextBlock x:Name="Contagem" Foreground="#B9A9B2" Margin="11,5,0,0" VerticalAlignment="Center"/></StackPanel>
        </DockPanel>
        <WrapPanel DockPanel.Dock="Top" Margin="0,0,8,8">
          <StackPanel x:Name="CampoArma" Orientation="Horizontal" Margin="0,0,20,6"><TextBlock Text="Nível da arma" Style="{StaticResource Rotulo}"/><TextBox x:Name="NivelArma" Width="58" ToolTip="De 0 a 255"/></StackPanel>
          <StackPanel x:Name="CampoArmadura" Orientation="Horizontal" Margin="0,0,20,6"><TextBlock Text="Nível da armadura" Style="{StaticResource Rotulo}"/><TextBox x:Name="NivelArmadura" Width="58" ToolTip="De 0 a 255"/></StackPanel>
          <StackPanel x:Name="CampoMutador" Orientation="Horizontal" Margin="0,0,20,6"><TextBlock Text="Nível do mutador" Style="{StaticResource Rotulo}"/><TextBox x:Name="NivelMutador" Width="58" ToolTip="No jogo normal vai até 10. O máximo aceito é 255."/></StackPanel>
          <StackPanel x:Name="CampoFragmento" Orientation="Horizontal" Margin="0,0,20,6"><TextBlock Text="Nível do fragmento" Style="{StaticResource Rotulo}"/><TextBox x:Name="NivelFragmento" Width="58" ToolTip="O padrão da lista é 31. O máximo aceito é 255."/></StackPanel>
          <StackPanel x:Name="CampoQuantidade" Orientation="Horizontal" Margin="0,0,20,6"><TextBlock Text="Quantidade" Style="{StaticResource Rotulo}"/><TextBox x:Name="Quantidade" Width="78" Text="1" ToolTip="Vale para materiais, consumíveis e munição"/></StackPanel>
          <StackPanel x:Name="CampoCopias" Orientation="Horizontal" Margin="0,0,0,6"><TextBlock Text="Cópias" Style="{StaticResource Rotulo}"/><TextBox x:Name="Copias" Width="50" Text="1" ToolTip="Quantas vezes o item cai (até 50)"/></StackPanel>
          <TextBlock x:Name="AvisoNivel" Foreground="#A08E98" VerticalAlignment="Center" Margin="18,0,0,6"/>
        </WrapPanel>
        <Border DockPanel.Dock="Bottom" Background="#19171F" CornerRadius="9" Margin="0,10,8,0" Padding="14,8" MinHeight="46"><DockPanel>
          <Button x:Name="Parar" DockPanel.Dock="Right" Content="Parar fila" Margin="12,0,0,0" Padding="12,5"/>
          <TextBlock x:Name="Rodape" VerticalAlignment="Center" FontSize="14" TextTrimming="CharacterEllipsis"/>
        </DockPanel></Border>
        <Grid>
          <ListBox x:Name="Lista" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource LinhaItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingPanel.ScrollUnit="Pixel">
            <ListBox.ItemTemplate><DataTemplate><DockPanel>
              <Border DockPanel.Dock="Left" Width="38" Height="38" CornerRadius="8" Background="#33232C" Margin="0,0,13,0" VerticalAlignment="Center">
                <Viewbox Width="19" Height="19"><Canvas Width="16" Height="16"><Path Data="{Binding Icone}" Fill="#F44463"/></Canvas></Viewbox></Border>
              <Button Tag="dropar" DockPanel.Dock="Right" Content="{Binding TextoBotao}" IsEnabled="{Binding Pode}" Background="{Binding CorBotao}" Width="100" FontWeight="SemiBold" Margin="6,0,0,0"/>
              <Button Tag="favorito" DockPanel.Dock="Right" Content="{Binding Estrela}" Foreground="#F44463" Background="Transparent" FontSize="17" Padding="8,3" Margin="8,0,0,0" ToolTip="Favoritar" Visibility="{Binding VisEstrela}"/>
              <StackPanel VerticalAlignment="Center">
                <TextBlock Text="{Binding Nome}" FontSize="15" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                <TextBlock Text="{Binding Descricao}" Visibility="{Binding VisDesc}" TextWrapping="Wrap" Foreground="#DDD3D8" Margin="0,3,0,2"/>
                <TextBlock Text="{Binding Detalhe}" Foreground="#A08E98" FontSize="12" TextTrimming="CharacterEllipsis" ToolTip="{Binding Detalhe}"/>
              </StackPanel>
            </DockPanel></DataTemplate></ListBox.ItemTemplate>
          </ListBox>
          <TextBlock x:Name="Vazio" HorizontalAlignment="Center" VerticalAlignment="Center" Foreground="#B9A9B2" FontSize="14" TextWrapping="Wrap" TextAlignment="Center" Visibility="Collapsed"/>
        </Grid>
      </DockPanel>
    </DockPanel>
    <Grid x:Name="Confirma" Background="#D9100F14" Visibility="Collapsed">
      <Border Background="#1A141C" BorderBrush="#682138" BorderThickness="1" CornerRadius="12" Padding="26,22" Width="430" HorizontalAlignment="Center" VerticalAlignment="Center">
        <StackPanel>
          <TextBlock x:Name="ConfTitulo" FontSize="19" FontWeight="SemiBold" TextWrapping="Wrap"/>
          <TextBlock x:Name="ConfTexto" Foreground="#DDD3D8" FontSize="14" TextWrapping="Wrap" Margin="0,10,0,20"/>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right"><Button x:Name="ConfNao" Content="Cancelar"/><Button x:Name="ConfSim" Content="Dropar" Background="#B51F43" Margin="10,0,0,0"/></StackPanel>
        </StackPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
'@
$script:Janela = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
foreach ($n in 'Instalar', 'Topo', 'Luz', 'Estado', 'Busca', 'Dica', 'Limpar', 'Titulo', 'Contagem', 'NivelArma', 'NivelArmadura', 'Copias', 'Quantidade', 'CampoArma', 'CampoArmadura', 'NivelMutador', 'NivelFragmento', 'CampoMutador', 'CampoFragmento', 'AvisoNivel', 'CampoQuantidade', 'CampoCopias',
    'Parar', 'Todos', 'Atualizar', 'Rodape', 'Categorias', 'Lista', 'Vazio', 'Confirma', 'ConfTitulo', 'ConfTexto', 'ConfSim', 'ConfNao') {
    Set-Variable -Scope Script -Name "ui$n" -Value $Janela.FindName($n)
}
$icone = Join-Path $Raiz 'lobo.ico'
if (Test-Path -LiteralPath $icone) { $Janela.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]$icone) }

# ---------- ações ----------
function Set-Aviso([string]$texto, [switch]$Erro) {
    $uiRodape.Text = $texto
    $uiRodape.Foreground = if ($Erro) { '#FF8FA3' } else { '#FAF7F8' }
}

function Get-Numero($caixa, [int]$min, [int]$max, [int]$padrao) {
    $n = 0
    if (-not [int]::TryParse($caixa.Text.Trim(), [ref]$n)) { $n = $padrao }
    $n = [Math]::Max($min, [Math]::Min($max, $n))
    if ($caixa.Text -ne "$n") { $caixa.Text = "$n" }
    return $n
}

function Get-Linha($item, [int]$copias, [int]$qtd, [int]$nArma, [int]$nArmadura, [int]$nMutador, [int]$nFragmento) {
    if ($item.Categoria -eq 'Características') { return "trait|$($item.Classe)" }
    $nivel = switch -Wildcard ($item.Categoria) { 'Armas *' { $nArma } 'Armaduras' { $nArmadura } 'Mutadores' { $nMutador } 'Fragmentos' { $nFragmento } default { '-' } }
    $q = if ($item.Categoria -in 'Materiais', 'Consumíveis', 'Munição') { $qtd } else { 1 }
    return "summon|$($item.Classe)|$copias|$q|$nivel"
}

function Test-Conectado {
    if (-not $PastaMod) { return $false }
    $f = Get-Item -LiteralPath (Join-Path $PastaMod 'status.txt') -ErrorAction SilentlyContinue
    return ($f -and ((Get-Date) - $f.LastWriteTime).TotalSeconds -lt 6)
}

function Send-Linhas([string[]]$linhas) {
    if (-not (Test-Conectado)) { Set-Aviso 'Não enviado: o jogo não está conectado.' -Erro; return $false }
    # O jogo pode estar lendo o arquivo neste instante; tenta de novo se estiver.
    for ($t = 0; $t -lt 10; $t++) {
        try { [IO.File]::AppendAllText((Join-Path $PastaMod 'comandos.txt'), (($linhas -join "`n") + "`n"), $Utf8); return $true }
        catch { Start-Sleep -Milliseconds 30 }
    }
    Set-Aviso 'Não consegui enviar. Tente de novo.' -Erro
    return $false
}

function Send-Itens($itens) {
    $c = Get-Numero $uiCopias 1 50 1
    $q = Get-Numero $uiQuantidade 1 999999 1
    $a = Get-Numero $uiNivelArma 0 $NivelMax 250
    $d = Get-Numero $uiNivelArmadura 0 $NivelMax $NivelMax
    $m = Get-Numero $uiNivelMutador 0 $NivelMax 10
    $f = Get-Numero $uiNivelFragmento 0 $NivelMax 31
    $linhas = @(foreach ($i in $itens) { Get-Linha $i $c $q $a $d $m $f })
    if (-not (Send-Linhas $linhas)) { return $false }
    foreach ($i in $itens) { $i.TextoBotao = 'De novo'; $i.CorBotao = '#33232C' }
    Set-Aviso $(if ($linhas.Count -eq 1) { "✓  $(@($itens)[0].Nome) enviado" } else { "✓  $($linhas.Count) itens na fila" })
    return $true
}

# O botão mostra "Enviado" por um instante e depois vira "De novo", marcando o que já foi dropado.
function Show-Enviado($botao) {
    $botao.Content = '✓ Enviado'
    $botao.Background = '#682138'
    $t = New-Object Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromMilliseconds(1100)
    $t.Tag = $botao
    $t.Add_Tick({ param($s, $e) $s.Stop(); $s.Tag.Content = 'De novo'; $s.Tag.Background = '#33232C' })
    $t.Start()
}

# Mostra o limite do jogo ao lado dos campos e destaca quando o número digitado passa dele.
function Update-AvisoNivel {
    $campos = @(@(@($uiCampoArma, $uiNivelArma), @($uiCampoArmadura, $uiNivelArmadura), @($uiCampoMutador, $uiNivelMutador), @($uiCampoFragmento, $uiNivelFragmento)) | Where-Object { $_[0].Visibility -eq 'Visible' })
    $passou = $false
    foreach ($p in $campos) { $v = 0L; if ([long]::TryParse($p[1].Text.Trim(), [ref]$v) -and $v -gt $NivelMax) { $passou = $true } }
    $uiAvisoNivel.Visibility = if (@($campos).Count) { 'Visible' } else { 'Collapsed' }
    $uiAvisoNivel.Text = if ($passou) { "O jogo só guarda nível até $NivelMax. Vai cair com $NivelMax." } else { "Nível máximo do jogo: $NivelMax" }
    $uiAvisoNivel.Foreground = if ($passou) { '#FF8FA3' } else { '#A08E98' }
}

function Show-Confirma([string]$titulo, [string]$texto, [scriptblock]$acao, [string]$botao = 'Dropar') {
    $uiConfSim.Content = $botao
    $script:AoConfirmar = $acao
    $uiConfTitulo.Text = $titulo
    $uiConfTexto.Text = $texto
    $uiConfirma.Visibility = 'Visible'
    [void]$uiConfNao.Focus()
}
function Hide-Confirma { $uiConfirma.Visibility = 'Collapsed'; $script:AoConfirmar = $null }

# ---------- inventário ----------
# O mod do inventário é separado do que dropa: desligar um não afeta o outro.
$script:Inventario = $null      # $null = ainda não foi lido
$script:EsperaInv = $null       # pedido em andamento: Senha, Limite, Ao (o que fazer com a resposta)
$script:MotivoInv = ''

function Test-InvInstalado {
    $destino = Join-Path $PastaInv 'Scripts\main.lua'
    $origem = Join-Path $Raiz 'mod\PainelInventario\Scripts\main.lua'
    return ($PastaInv -and (Test-Path -LiteralPath $destino) -and (Test-Path -LiteralPath (Join-Path $PastaInv 'enabled.txt')) -and ([IO.File]::ReadAllText($destino) -ceq [IO.File]::ReadAllText($origem)))
}
function Install-Inv {
    New-Item -ItemType Directory -Force -Path (Join-Path $PastaInv 'Scripts') | Out-Null
    Copy-Item -LiteralPath (Join-Path $Raiz 'mod\PainelInventario\Scripts\main.lua') -Destination (Join-Path $PastaInv 'Scripts\main.lua') -Force
    [IO.File]::WriteAllText((Join-Path $PastaInv 'enabled.txt'), '')
}

function Send-PedidoInv([string]$pedido, [string]$resto, [scriptblock]$ao) {
    if ($EsperaInv) { Set-Aviso 'Espere a resposta do jogo.'; return $false }
    $senha = [Guid]::NewGuid().ToString('N').Substring(0, 12)
    try {
        # Grava ao lado e renomeia, para o jogo nunca ler um pedido pela metade.
        $tmp = Join-Path $PastaInv 'pedido.tmp'
        [IO.File]::WriteAllText($tmp, "$pedido|$senha$resto`n", $Utf8)
        Move-Item -LiteralPath $tmp -Destination (Join-Path $PastaInv 'pedido.txt') -Force
    }
    catch { Set-Aviso 'Não consegui falar com o jogo. Tente de novo.' -Erro; return $false }
    $script:EsperaInv = @{ Senha = $senha; Limite = (Get-Date).AddSeconds(6); Ao = $ao }
    $relogioInv.Start()
    return $true
}

function Read-RespostaInv {
    $e = $EsperaInv
    if (-not $e) { $relogioInv.Stop(); return }
    $linhas = $null
    try { $linhas = [IO.File]::ReadAllLines((Join-Path $PastaInv 'resposta.txt')) } catch { }
    if ($linhas -and $linhas.Count -ge 2 -and $linhas[-1] -eq 'fim' -and $linhas[0].StartsWith("$($e.Senha)|")) {
        $relogioInv.Stop(); $script:EsperaInv = $null
        $cab = $linhas[0].Split('|')
        if ($linhas.Count -gt 2 -or $cab[1] -eq 'ok') { $script:Inventario = @(ConvertTo-Inventario $linhas) }
        & $e.Ao ($cab[1] -eq 'ok') $cab[2]
    }
    elseif ((Get-Date) -gt $e.Limite) {
        $relogioInv.Stop(); $script:EsperaInv = $null
        # Sem resposta, o pedido não pode ficar guardado e ser atendido mais tarde.
        Remove-Item -LiteralPath (Join-Path $PastaInv 'pedido.txt') -Force -ErrorAction SilentlyContinue
        & $e.Ao $false 'O jogo não respondeu. Clique em Atualizar para conferir. Se acabou de ativar o inventário, feche e abra o jogo.'
    }
}

function ConvertTo-Inventario([string[]]$linhas) {
    foreach ($l in $linhas[1..($linhas.Count - 2)]) {
        $p = $l.Split('|')
        if ($p.Count -lt 7) { continue }
        $base = $PorClasse[($p[1] -split '\.')[-1].ToLowerInvariant()]
        # Mostra só o que está no catálogo; peças internas do jogo ficam de fora.
        if (-not $base -or $p[5] -eq '1') { continue }
        $motivo = if ($p[4] -ne '-1') { 'equipado' } elseif ($p[6] -eq '1') { 'encaixado em arma' } elseif ($base.Categoria -eq 'Missão') { 'item de missão' } else { '' }
        $partes = @($base.Categoria)
        if ($base.Categoria -like 'Armas *' -or $base.Categoria -in 'Mutadores', 'Fragmentos') { $partes += "nível $($p[3])" }
        if ([int]$p[2] -gt 1) { $partes += "$($p[2]) unidades" }
        if ($motivo) { $partes += $motivo }
        [pscustomobject]@{
            Inventario = $true; Id = [int]$p[0]; ClasseJogo = $p[1]; Qtd = [int]$p[2]
            Nome = $base.Nome; Categoria = $base.Categoria; Classe = $base.Classe
            Descricao = $base.Descricao; VisDesc = $base.VisDesc; Icone = $base.Icone
            Detalhe = $partes -join '  ·  '
            BuscaNome = $base.BuscaNome; Busca = "$($base.Busca) $(ConvertTo-Busca $motivo)"
            Estrela = ''; VisEstrela = 'Collapsed'; Pode = (-not $motivo)
            TextoBotao = $(if ($motivo -eq 'item de missão') { 'Protegido' } elseif ($motivo) { 'Em uso' } else { 'Remover' }); CorBotao = '#33232C'
        }
    }
}

# Guarda uma cópia do save antes de cada remoção; sem a cópia, nada é removido.
function Save-Copia {
    $origem = Join-Path $env:USERPROFILE 'Saved Games\Remnant2\Steam'
    if (-not @(Get-ChildItem -LiteralPath $origem -Recurse -Filter 'profile.sav' -ErrorAction SilentlyContinue).Count) { throw 'save não encontrado' }
    $pasta = Join-Path $Raiz 'Copias do save'
    $destino = Join-Path $pasta (Get-Date -Format 'yyyy-MM-dd HH-mm-ss-fff')
    New-Item -ItemType Directory -Force -Path $pasta | Out-Null
    Copy-Item -LiteralPath $origem -Destination $destino -Recurse
    if (-not @(Get-ChildItem -LiteralPath $destino -Recurse -Filter 'profile.sav').Count) { throw 'a cópia ficou incompleta' }
}

function Request-Inventario {
    if (-not $PastaInv) { return }
    if (Send-PedidoInv 'listar' '' { param($ok, $msg) $script:MotivoInv = $msg; if ($ok) { Set-Aviso "✓  $(@($Inventario).Count) itens no inventário" } else { Set-Aviso $msg -Erro }; Show-SeInventario }) { Set-Aviso 'Lendo seu inventário...' }
}
function Show-SeInventario {
    $AbaInv.Qtd = if ($null -eq $Inventario) { '' } else { @($Inventario).Count }
    $uiCategorias.Items.Refresh()
    if ("$($uiCategorias.SelectedItem.Nome)" -eq 'Meu inventário') { Update-Lista }
}

function Remove-DoInventario($item) {
    $qtd = 1
    if ($item.Qtd -gt 1) { $qtd = Get-Numero $uiQuantidade 1 $item.Qtd 1 }
    $script:PendenteInv = $item; $script:QtdInv = $qtd
    $quanto = if ($item.Qtd -gt 1) { "Vão sair $qtd de $($item.Qtd)." } else { 'Ele sai do personagem que você está usando agora.' }
    Show-Confirma "Remover $($item.Nome)?" "$quanto Isso não tem desfazer. Antes, guardo uma cópia do seu save." {
        try { Save-Copia } catch { Set-Aviso "Nada foi removido: não consegui copiar o save ($($_.Exception.Message))." -Erro; return }
        $script:NomeInv = $PendenteInv.Nome
        if (Send-PedidoInv 'remover' "|$($PendenteInv.Id)|$($PendenteInv.ClasseJogo)|$QtdInv" { param($ok, $msg) if ($ok) { Set-Aviso "✓  $NomeInv removido" } else { Set-Aviso "$NomeInv não foi removido: $msg" -Erro }; Show-SeInventario }) { Set-Aviso "Removendo $NomeInv..." }
    } 'Remover'
}

function Update-ListaInventario {
    $termos = @((ConvertTo-Busca $uiBusca.Text).Split(' ', [StringSplitOptions]::RemoveEmptyEntries))
    $r = New-Object Collections.ArrayList
    foreach ($i in $Inventario) {
        $ok = $true
        foreach ($t in $termos) { if (-not $i.Busca.Contains($t)) { $ok = $false; break } }
        if ($ok) { [void]$r.Add($i) }
    }
    $script:Visiveis = $r
    $uiLista.ItemsSource = $r
    $instalado = Test-InvInstalado
    $uiTitulo.Text = 'Meu inventário'
    $uiContagem.Text = if ($null -eq $Inventario) { '' } elseif ($termos.Count) { "$($r.Count) de $(@($Inventario).Count)" } else { "$($r.Count) itens" }
    $uiDica.Text = 'Buscar só no seu inventário'
    $uiDica.Visibility = if ($uiBusca.Text) { 'Collapsed' } else { 'Visible' }
    $uiLimpar.Visibility = if ($uiBusca.Text) { 'Visible' } else { 'Collapsed' }
    $uiAtualizar.Content = if ($instalado) { 'Atualizar' } else { 'Ativar inventário' }
    $uiVazio.Text = if (-not $instalado) { "Clique em Ativar inventário e depois feche e abra o jogo." } elseif ($null -eq $Inventario) { if ($MotivoInv) { $MotivoInv } else { 'Entre no mundo com o personagem e clique em Atualizar.' } } elseif ($termos.Count) { 'Nada encontrado no seu inventário.' } else { 'Seu inventário está vazio.' }
    $uiVazio.Visibility = if ($r.Count) { 'Collapsed' } else { 'Visible' }
    foreach ($x in $uiCampoArma, $uiCampoArmadura, $uiCampoMutador, $uiCampoFragmento, $uiCampoCopias, $uiTodos) { $x.Visibility = 'Collapsed' }
    Update-AvisoNivel
    $uiCampoQuantidade.Visibility = if (@($r | Where-Object { $_.Qtd -gt 1 -and $_.Pode }).Count) { 'Visible' } else { 'Collapsed' }
}

function Update-Lista {
    $cat = "$($uiCategorias.SelectedItem.Nome)"
    $uiAtualizar.Visibility = if ($cat -eq 'Meu inventário') { 'Visible' } else { 'Collapsed' }
    if ($cat -eq 'Meu inventário') { Update-ListaInventario; return }
    $uiCampoCopias.Visibility = 'Visible'
    $termos = @((ConvertTo-Busca $uiBusca.Text).Split(' ', [StringSplitOptions]::RemoveEmptyEntries))
    $r = New-Object Collections.ArrayList
    $porEfeito = New-Object Collections.ArrayList  # achados só pela descrição: vão depois dos achados pelo nome
    $tipos = @{}
    $naAba = 0
    foreach ($i in $Itens) {
        # A busca vale só para a aba aberta; em "Tudo", procura em todos os itens.
        if ($cat -eq 'Favoritos') { if (-not $Favs.Contains($i.Classe)) { continue } }
        elseif ($cat -ne 'Tudo' -and $i.Categoria -ne $cat) { continue }
        $naAba++
        $ok = $true
        foreach ($t in $termos) { if (-not $i.Busca.Contains($t)) { $ok = $false; break } }
        if (-not $ok) { continue }
        $tipos[$i.Categoria] = $true
        $peloNome = $true
        foreach ($t in $termos) { if (-not $i.BuscaNome.Contains($t)) { $peloNome = $false; break } }
        if ($peloNome) { [void]$r.Add($i) } else { [void]$porEfeito.Add($i) }
    }
    $r.AddRange($porEfeito)
    $script:Visiveis = $r
    $uiLista.ItemsSource = $r
    if ($r.Count) { $uiLista.ScrollIntoView($r[0]) }

    $uiTitulo.Text = $cat
    $uiContagem.Text = if ($termos.Count) { "$($r.Count) de $naAba" } elseif ($r.Count -eq 1) { '1 item' } else { "$($r.Count) itens" }
    $uiDica.Text = if ($cat -eq 'Tudo') { 'Buscar em todos os itens: nome em inglês ou efeito' } else { "Buscar só em $cat" }
    $uiDica.Visibility = if ($uiBusca.Text) { 'Collapsed' } else { 'Visible' }
    $uiLimpar.Visibility = if ($uiBusca.Text) { 'Visible' } else { 'Collapsed' }
    $uiVazio.Text = if ($cat -eq 'Favoritos' -and -not $termos.Count) { 'Clique na estrela de um item para ele aparecer aqui.' } elseif ($cat -ne 'Tudo') { "Nada encontrado em $cat.`nPara procurar em todos os itens, abra a aba Tudo." } else { "Nenhum item encontrado.`nTente o nome em inglês ou outra palavra do efeito." }
    $uiVazio.Visibility = if ($r.Count) { 'Collapsed' } else { 'Visible' }
    $uiTodos.Visibility = if ($r.Count -gt 1) { 'Visible' } else { 'Collapsed' }

    # Cada campo só aparece quando vale para algum item da lista.
    $uiCampoArma.Visibility = if (@($tipos.Keys | Where-Object { $_ -like 'Armas *' }).Count) { 'Visible' } else { 'Collapsed' }
    $uiCampoArmadura.Visibility = if ($tipos['Armaduras']) { 'Visible' } else { 'Collapsed' }
    $uiCampoMutador.Visibility = if ($tipos['Mutadores']) { 'Visible' } else { 'Collapsed' }
    $uiCampoFragmento.Visibility = if ($tipos['Fragmentos']) { 'Visible' } else { 'Collapsed' }
    Update-AvisoNivel
    $uiCampoQuantidade.Visibility = if ($tipos['Materiais'] -or $tipos['Consumíveis'] -or $tipos['Munição']) { 'Visible' } else { 'Collapsed' }
}

function Test-Instalado {
    $destino = Join-Path $PastaMod 'Scripts\main.lua'
    $origem = Join-Path $Raiz 'mod\PainelDrop\Scripts\main.lua'
    return ($PastaMod -and (Test-Path -LiteralPath $destino) -and ([IO.File]::ReadAllText($destino) -ceq [IO.File]::ReadAllText($origem)))
}

function Install-Mod {
    New-Item -ItemType Directory -Force -Path (Join-Path $PastaMod 'Scripts') | Out-Null
    Copy-Item -LiteralPath (Join-Path $Raiz 'mod\PainelDrop\Scripts\main.lua') -Destination (Join-Path $PastaMod 'Scripts\main.lua') -Force
    [IO.File]::WriteAllText((Join-Path $PastaMod 'enabled.txt'), '')
}

function Update-Estado {
    $conectado = Test-Conectado
    $rodando = [bool](Get-Process 'Remnant2-Win64-Shipping' -ErrorAction SilentlyContinue)
    $instalado = $PastaMod -and (Test-Instalado)
    $uiInstalar.Visibility = if ($instalado -or -not $PastaMod) { 'Collapsed' } else { 'Visible' }
    $cor = '#F44463'; $fila = 0
    if (-not $PastaMod) { $txt = 'Não achei o Remnant 2 com o mod do console instalado' }
    elseif ($conectado) {
        $cor = '#4CC38A'; $txt = 'Conectado ao jogo'
        try {
            $s = [IO.File]::ReadAllText((Join-Path $PastaMod 'status.txt')).Split('|')
            if ($s.Count -ge 4) { $fila = [int]$s[2]; $txt = "Conectado  ·  $($s[3])"; if ($fila -gt 0) { $txt += "  ·  $fila na fila" } }
        } catch { }
    }
    elseif (-not $instalado) { $txt = 'Falta instalar a ligação com o jogo' }
    elseif ($rodando) { $cor = '#E8B04B'; $txt = 'Jogo aberto sem resposta. Feche e abra o jogo de novo.' }
    else { $txt = 'Jogo fechado' }
    $uiLuz.Fill = $cor
    $uiEstado.Text = $txt
    $uiParar.IsEnabled = $conectado
}

# ---------- eventos ----------
$grupos = @{}
foreach ($g in ($Itens | Group-Object Categoria)) { $grupos[$g.Name] = $g.Count }
$script:Abas = @(foreach ($c in (@('Meu inventário', 'Favoritos', 'Tudo') + @($Itens | ForEach-Object Categoria | Select-Object -Unique))) {
        [pscustomobject]@{ Nome = $c; Icone = $Icones[$c]; Qtd = $(if ($c -eq 'Meu inventário') { '' } elseif ($c -eq 'Favoritos') { $Favs.Count } elseif ($c -eq 'Tudo') { $Itens.Count } else { $grupos[$c] }) }
    })
$script:AbaInv = $Abas[0]; $script:AbaFav = $Abas[1]
$uiCategorias.ItemsSource = $Abas
$uiCategorias.SelectedItem = if ($Favs.Count) { $AbaFav } else { $Abas[3] }
$uiNivelArma.Text = "$([Math]::Min([int]$Cfg.NivelArma, $NivelMax))"; $uiNivelArmadura.Text = "$([Math]::Min([int]$Cfg.NivelArmadura, $NivelMax))"
$uiNivelMutador.Text = "$($Cfg.NivelMutador)"; $uiNivelFragmento.Text = "$($Cfg.NivelFragmento)"
foreach ($x in $uiNivelArma, $uiNivelArmadura, $uiNivelMutador, $uiNivelFragmento) { $x.Add_TextChanged({ Update-AvisoNivel }) }
$uiTopo.IsChecked = [bool]$Cfg.Topo; $Janela.Topmost = [bool]$Cfg.Topo

$script:relogioInv = New-Object Windows.Threading.DispatcherTimer
$relogioInv.Interval = [TimeSpan]::FromMilliseconds(200)
$relogioInv.Add_Tick({ Read-RespostaInv })
$uiCategorias.Add_SelectionChanged({
        if (-not $uiCategorias.SelectedItem) { return }
        Update-Lista
        # Ao abrir a aba, a lista é lida de novo: o personagem ou os itens podem ter mudado.
        if ($uiCategorias.SelectedItem.Nome -eq 'Meu inventário' -and -not $EsperaInv -and (Test-InvInstalado) -and (Test-Conectado)) { Request-Inventario }
    })
$uiAtualizar.Add_Click({
        if (Test-InvInstalado) { Request-Inventario; return }
        try { Install-Inv; Set-Aviso 'Inventário ativado. Feche e abra o jogo.' } catch { Set-Aviso "Não consegui ativar: $($_.Exception.Message)" -Erro }
        Update-Lista
    })
$uiBusca.Add_TextChanged({ Update-Lista })
$uiLimpar.Add_Click({ $uiBusca.Text = ''; [void]$uiBusca.Focus() })
$uiTopo.Add_Click({ $Janela.Topmost = [bool]$uiTopo.IsChecked })
$uiParar.Add_Click({ if (Send-Linhas @('cancelar')) { Set-Aviso 'Fila cancelada' } })
$uiInstalar.Add_Click({
        try { Install-Mod; Set-Aviso 'Instalado. Feche e abra o jogo de novo.' } catch { Set-Aviso "Não consegui instalar: $($_.Exception.Message)" -Erro }
        Update-Estado
    })
$uiConfNao.Add_Click({ Hide-Confirma })
$uiConfSim.Add_Click({ $acao = $AoConfirmar; Hide-Confirma; if ($acao) { & $acao } })
$Janela.Add_PreviewKeyDown({ param($s, $e) if ($e.Key -eq 'Escape' -and $uiConfirma.Visibility -eq 'Visible') { Hide-Confirma; $e.Handled = $true } })
$uiTodos.Add_Click({
        $script:Pendentes = @($Visiveis)
        $copias = Get-Numero $uiCopias 1 50 1
        $total = $Pendentes.Count * $copias
        $aviso = if (@($Pendentes | Where-Object Categoria -eq 'Missão').Count) { ' A lista tem itens de missão, que podem bagunçar o progresso do save.' } else { '' }
        Show-Confirma "Dropar $($Pendentes.Count) itens de uma vez?" "Vão cair $total no chão, uns 5 por segundo.$aviso" { if (Send-Itens $Pendentes) { $uiLista.Items.Refresh() } }
    })
$uiLista.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler] {
        param($origem, $e)
        $botao = $e.OriginalSource; $item = $botao.DataContext
        if ($botao.Tag -eq 'dropar' -and $item.Inventario) { Remove-DoInventario $item }
        elseif ($botao.Tag -eq 'dropar') {
            if ($item.Categoria -eq 'Missão') {
                $script:Pendentes = @($item); $script:BotaoPendente = $botao
                Show-Confirma 'Dropar item de missão?' "$($item.Nome) pode bagunçar o progresso do save." { if (Send-Itens $Pendentes) { Show-Enviado $BotaoPendente } }
                return
            }
            if (Send-Itens @($item)) { Show-Enviado $botao }
        }
        elseif ($botao.Tag -eq 'favorito') {
            if ($Favs.Remove($item.Classe)) { $item.Estrela = [string][char]0x2606 } else { [void]$Favs.Add($item.Classe); $item.Estrela = [string][char]0x2605 }
            $botao.Content = $item.Estrela
            $Cfg.Favoritos = @($Favs)
            Save-Config
            $AbaFav.Qtd = $Favs.Count
            $uiCategorias.Items.Refresh()
            if ("$($uiCategorias.SelectedItem.Nome)" -eq 'Favoritos') { Update-Lista }
        }
    })
$Janela.Add_SourceInitialized({
        # Barra de título na cor do fundo (Windows 11); no Windows 10 fica só escura.
        $h = (New-Object Windows.Interop.WindowInteropHelper $Janela).Handle
        $sim = 1; $fundo = 0x00140F10; $texto = 0x00F8F7FA   # cores em BGR
        [void][Lone.Win]::DwmSetWindowAttribute($h, 20, [ref]$sim, 4)
        [void][Lone.Win]::DwmSetWindowAttribute($h, 35, [ref]$fundo, 4)
        [void][Lone.Win]::DwmSetWindowAttribute($h, 36, [ref]$texto, 4)
    })
$Janela.Add_Closing({
        $Cfg.NivelArma = Get-Numero $uiNivelArma 0 $NivelMax 250
        $Cfg.NivelArmadura = Get-Numero $uiNivelArmadura 0 $NivelMax $NivelMax
        $Cfg.NivelMutador = Get-Numero $uiNivelMutador 0 $NivelMax 10
        $Cfg.NivelFragmento = Get-Numero $uiNivelFragmento 0 $NivelMax 31
        $Cfg.Topo = [bool]$uiTopo.IsChecked
        try { Save-Config } catch { }
    })

$relogio = New-Object Windows.Threading.DispatcherTimer
$relogio.Interval = [TimeSpan]::FromSeconds(1)
$relogio.Add_Tick({ try { Update-Estado } catch { } })

Set-Aviso 'Escolha um item e clique em Dropar.'
Update-Lista
Update-Estado
if ($Teste) { return }
[void][Lone.Win]::SetCurrentProcessExplicitAppUserModelID('LoneTrainer')
$relogio.Start()
[void]$uiBusca.Focus()
[void]$Janela.ShowDialog()
