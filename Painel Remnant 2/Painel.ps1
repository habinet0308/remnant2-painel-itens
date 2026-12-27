# Painel de itens do Remnant 2. Abra pelo arquivo "Abrir Painel.cmd".
param([switch]$Teste)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$script:Raiz = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:ArqConfig = Join-Path $Raiz 'config.json'
$script:Utf8 = New-Object Text.UTF8Encoding($false)

# ---------- configuração e jogo ----------
$script:Cfg = [pscustomobject]@{ NivelArma = 250; NivelArmadura = 500; Topo = $true; Pasta = ''; Favoritos = @() }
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
$script:PastaMod = if ($Cfg.Pasta) { Join-Path $Cfg.Pasta 'Mods\PainelDrop' } else { '' }

# ---------- catálogo ----------
$script:Favs = New-Object 'Collections.Generic.HashSet[string]'
foreach ($f in $Cfg.Favoritos) { [void]$Favs.Add($f) }
$script:Itens = foreach ($i in (Import-Csv -LiteralPath (Join-Path $Raiz 'itens.csv') -Delimiter ';' -Encoding UTF8)) {
    [pscustomobject]@{
        Nome = $i.Nome; Categoria = $i.Categoria; Origem = $i.Origem; Classe = $i.Classe
        Detalhe = "$($i.Categoria)  ·  $($i.Origem)"
        Busca = "$($i.Nome) $($i.Categoria) $($i.Origem) $($i.Classe)".ToLowerInvariant()
        Estrela = $(if ($Favs.Contains($i.Classe)) { [string][char]0x2605 } else { [string][char]0x2606 })
    }
}

# ---------- janela ----------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Painel Remnant 2" Width="820" Height="680" MinWidth="680" MinHeight="460"
        Background="#17191C" Foreground="#E6E3DC" FontFamily="Segoe UI" FontSize="13">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="#E6E3DC"/><Setter Property="Background" Value="#2A2E33"/>
      <Setter Property="Padding" Value="12,6"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="4" Padding="{TemplateBinding Padding}" BorderThickness="1" BorderBrush="Transparent">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#D9A441"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#E6E3DC"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.7"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#22262A"/><Setter Property="Foreground" Value="#E6E3DC"/>
      <Setter Property="CaretBrush" Value="#E6E3DC"/><Setter Property="BorderBrush" Value="#444A51"/>
      <Setter Property="Padding" Value="6,5"/><Setter Property="VerticalContentAlignment" Value="Center"/>
    </Style>
    <Style TargetType="ListBoxItem">
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Foreground" Value="#E6E3DC"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem">
        <Border x:Name="b" Background="Transparent" CornerRadius="4" Padding="10,5"><ContentPresenter/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#22262A"/></Trigger>
          <Trigger Property="IsSelected" Value="True"><Setter TargetName="b" Property="Background" Value="#343A40"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <DockPanel Margin="14">
    <DockPanel DockPanel.Dock="Top" Margin="0,0,0,10">
      <Button x:Name="Instalar" DockPanel.Dock="Right" Content="Instalar no jogo" Background="#8A5A14" Margin="10,0,0,0"/>
      <CheckBox x:Name="Topo" DockPanel.Dock="Right" Content="Sempre no topo" Foreground="#E6E3DC" VerticalAlignment="Center"/>
      <Ellipse x:Name="Luz" Width="11" Height="11" Fill="#C4513F" Margin="0,0,8,0"/>
      <TextBlock x:Name="Estado" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Text="Verificando..."/>
    </DockPanel>
    <DockPanel DockPanel.Dock="Top" Margin="0,0,0,10"><TextBlock Text="Buscar" VerticalAlignment="Center" Margin="0,0,10,0"/><TextBox x:Name="Busca" FontSize="15" ToolTip="Buscar pelo nome em inglês"/></DockPanel>
    <WrapPanel DockPanel.Dock="Top" Margin="0,0,0,10">
      <TextBlock Text="Nível das armas" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBox x:Name="NivelArma" Width="60" Margin="0,0,16,0"/>
      <TextBlock Text="Nível das armaduras" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBox x:Name="NivelArmadura" Width="60" Margin="0,0,16,0"/>
      <TextBlock Text="Cópias" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBox x:Name="Copias" Width="46" Text="1" Margin="0,0,16,0"/>
      <TextBlock Text="Quantidade" VerticalAlignment="Center" Margin="0,0,6,0" ToolTip="Vale para materiais, consumíveis e munição"/><TextBox x:Name="Quantidade" Width="70" Text="1" ToolTip="Vale para materiais, consumíveis e munição"/>
    </WrapPanel>
    <DockPanel DockPanel.Dock="Bottom" Margin="0,10,0,0">
      <Button x:Name="Parar" DockPanel.Dock="Right" Content="Parar fila" Margin="8,0,0,0"/>
      <Button x:Name="Todos" DockPanel.Dock="Right" Content="Dropar todos da lista"/>
      <TextBlock x:Name="Rodape" VerticalAlignment="Center" Foreground="#A9ADB2" TextTrimming="CharacterEllipsis"/>
    </DockPanel>
    <ListBox x:Name="Categorias" DockPanel.Dock="Left" Width="190" Background="Transparent" BorderThickness="0" Margin="0,0,10,0"/>
    <Grid>
      <ListBox x:Name="Lista" Background="#1C1F22" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
        <ListBox.ItemTemplate><DataTemplate><DockPanel>
          <Button Tag="dropar" DockPanel.Dock="Right" Content="Dropar" Background="#8A5A14"/>
          <Button Tag="favorito" DockPanel.Dock="Left" Content="{Binding Estrela}" Foreground="#D9A441" Background="Transparent" FontSize="16" Padding="6,2" Margin="0,0,8,0" ToolTip="Favoritar"/>
          <StackPanel VerticalAlignment="Center"><TextBlock Text="{Binding Nome}" FontSize="14" TextTrimming="CharacterEllipsis"/><TextBlock Text="{Binding Detalhe}" Foreground="#A9ADB2" FontSize="12"/></StackPanel>
        </DockPanel></DataTemplate></ListBox.ItemTemplate>
      </ListBox>
      <TextBlock x:Name="Vazio" Text="Nenhum item encontrado. Tente o nome em inglês." HorizontalAlignment="Center" VerticalAlignment="Center" Foreground="#A9ADB2" Visibility="Collapsed"/>
    </Grid>
  </DockPanel>
</Window>
'@
$script:Janela = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
foreach ($n in 'Instalar', 'Topo', 'Luz', 'Estado', 'Busca', 'NivelArma', 'NivelArmadura', 'Copias', 'Quantidade', 'Parar', 'Todos', 'Rodape', 'Categorias', 'Lista', 'Vazio') {
    Set-Variable -Scope Script -Name "ui$n" -Value $Janela.FindName($n)
}

# ---------- ações ----------
function Get-Numero($caixa, [int]$min, [int]$max, [int]$padrao) {
    $n = 0
    if (-not [int]::TryParse($caixa.Text.Trim(), [ref]$n)) { $n = $padrao }
    $n = [Math]::Max($min, [Math]::Min($max, $n))
    if ($caixa.Text -ne "$n") { $caixa.Text = "$n" }
    return $n
}

function Get-Linha($item, [int]$copias, [int]$qtd, [int]$nArma, [int]$nArmadura) {
    if ($item.Categoria -eq 'Características') { return "trait|$($item.Classe)" }
    $nivel = switch -Wildcard ($item.Categoria) { 'Armas *' { $nArma } 'Armaduras' { $nArmadura } 'Mutadores' { 10 } 'Fragmentos' { 31 } default { '-' } }
    $q = if ($item.Categoria -in 'Materiais', 'Consumíveis', 'Munição') { $qtd } else { 1 }
    return "summon|$($item.Classe)|$copias|$q|$nivel"
}

function Test-Conectado {
    if (-not $PastaMod) { return $false }
    $f = Get-Item -LiteralPath (Join-Path $PastaMod 'status.txt') -ErrorAction SilentlyContinue
    return ($f -and ((Get-Date) - $f.LastWriteTime).TotalSeconds -lt 6)
}

function Send-Linhas([string[]]$linhas) {
    if (-not (Test-Conectado)) { $uiRodape.Text = 'Não enviado: o jogo não está conectado.'; return $false }
    # O jogo pode estar lendo o arquivo neste instante; tenta de novo se estiver.
    for ($t = 0; $t -lt 10; $t++) {
        try { [IO.File]::AppendAllText((Join-Path $PastaMod 'comandos.txt'), (($linhas -join "`n") + "`n"), $Utf8); return $true }
        catch { Start-Sleep -Milliseconds 30 }
    }
    $uiRodape.Text = 'Não consegui enviar. Tente de novo.'
    return $false
}

function Send-Itens($itens) {
    $c = Get-Numero $uiCopias 1 50 1
    $q = Get-Numero $uiQuantidade 1 999999 1
    $a = Get-Numero $uiNivelArma 0 99999 250
    $d = Get-Numero $uiNivelArmadura 0 99999 500
    $linhas = @(foreach ($i in $itens) { Get-Linha $i $c $q $a $d })
    if (Send-Linhas $linhas) {
        $uiRodape.Text = if ($linhas.Count -eq 1) { "Enviado: $(@($itens)[0].Nome)" } else { "$($linhas.Count) itens na fila" }
    }
}

function Update-Lista {
    $cat = "$($uiCategorias.SelectedItem)"
    $termos = @($uiBusca.Text.ToLowerInvariant().Split(' ', [StringSplitOptions]::RemoveEmptyEntries))
    $r = New-Object Collections.ArrayList
    foreach ($i in $Itens) {
        # A busca procura em tudo; sem busca, vale a categoria escolhida.
        if ($termos.Count) { $ok = $true; foreach ($t in $termos) { if (-not $i.Busca.Contains($t)) { $ok = $false; break } }; if (-not $ok) { continue } }
        elseif ($cat -eq 'Favoritos') { if (-not $Favs.Contains($i.Classe)) { continue } }
        elseif ($cat -ne 'Tudo' -and $i.Categoria -ne $cat) { continue }
        [void]$r.Add($i)
    }
    $script:Visiveis = $r
    $uiLista.ItemsSource = $r
    $uiVazio.Text = if ($cat -eq 'Favoritos' -and -not $termos.Count) { 'Clique na estrela de um item para ele aparecer aqui.' } else { 'Nenhum item encontrado. Tente o nome em inglês.' }
    $uiVazio.Visibility = if ($r.Count) { 'Collapsed' } else { 'Visible' }
    $uiTodos.Content = "Dropar todos da lista ($($r.Count))"
    $uiTodos.IsEnabled = $r.Count -gt 0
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
    $cor = '#C4513F'
    if (-not $PastaMod) { $txt = 'Não achei o Remnant 2 com o mod do console instalado' }
    elseif ($conectado) {
        $cor = '#6FAF5B'; $txt = 'Conectado ao jogo'
        try {
            $s = [IO.File]::ReadAllText((Join-Path $PastaMod 'status.txt')).Split('|')
            if ($s.Count -ge 4) { $txt = "Conectado  ·  $($s[3])"; if ([int]$s[2] -gt 0) { $txt += "  ·  $($s[2]) na fila" } }
        } catch { }
    }
    elseif (-not $instalado) { $txt = 'Falta instalar a ligação com o jogo' }
    elseif ($rodando) { $cor = '#D9A441'; $txt = 'Jogo aberto sem resposta. Feche e abra o jogo de novo.' }
    else { $txt = 'Jogo fechado' }
    $uiLuz.Fill = $cor
    $uiEstado.Text = $txt
}

# ---------- eventos ----------
$cats = @('Favoritos', 'Tudo') + @($Itens | ForEach-Object Categoria | Select-Object -Unique)
$uiCategorias.ItemsSource = $cats
$uiCategorias.SelectedItem = if ($Favs.Count) { 'Favoritos' } else { 'Armas curtas' }
$uiNivelArma.Text = "$($Cfg.NivelArma)"; $uiNivelArmadura.Text = "$($Cfg.NivelArmadura)"
$uiTopo.IsChecked = [bool]$Cfg.Topo; $Janela.Topmost = [bool]$Cfg.Topo

$uiCategorias.Add_SelectionChanged({ if ($uiBusca.Text) { $uiBusca.Text = '' } else { Update-Lista } })
$uiBusca.Add_TextChanged({ Update-Lista })
$uiTopo.Add_Click({ $Janela.Topmost = [bool]$uiTopo.IsChecked })
$uiParar.Add_Click({ if (Send-Linhas @('cancelar')) { $uiRodape.Text = 'Fila cancelada' } })
$uiInstalar.Add_Click({
        try { Install-Mod; $uiRodape.Text = 'Instalado. Feche e abra o jogo de novo.' } catch { $uiRodape.Text = "Não consegui instalar: $($_.Exception.Message)" }
        Update-Estado
    })
$uiTodos.Add_Click({
        $n = $Visiveis.Count
        $copias = Get-Numero $uiCopias 1 50 1
        $aviso = if (@($Visiveis | Where-Object Categoria -eq 'Missão').Count) { "`n`nA lista tem itens de missão, que podem bagunçar o progresso do save." } else { '' }
        $resp = [Windows.MessageBox]::Show($Janela, "Dropar $n itens, $copias cópia(s) de cada?$aviso", 'Dropar todos', 'YesNo', 'Question', 'No')
        if ($resp -eq 'Yes') { Send-Itens $Visiveis }
    })
$uiLista.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler] {
        param($origem, $e)
        $botao = $e.OriginalSource; $item = $botao.DataContext
        if ($botao.Tag -eq 'dropar') {
            if ($item.Categoria -eq 'Missão') {
                $resp = [Windows.MessageBox]::Show($Janela, "$($item.Nome) é item de missão e pode bagunçar o progresso do save. Dropar mesmo assim?", 'Item de missão', 'YesNo', 'Warning', 'No')
                if ($resp -ne 'Yes') { return }
            }
            Send-Itens @($item)
        }
        elseif ($botao.Tag -eq 'favorito') {
            if ($Favs.Remove($item.Classe)) { $item.Estrela = [string][char]0x2606 } else { [void]$Favs.Add($item.Classe); $item.Estrela = [string][char]0x2605 }
            $botao.Content = $item.Estrela
            $Cfg.Favoritos = @($Favs)
            Save-Config
            if ("$($uiCategorias.SelectedItem)" -eq 'Favoritos' -and -not $uiBusca.Text) { Update-Lista }
        }
    })
$Janela.Add_Closing({
        $Cfg.NivelArma = Get-Numero $uiNivelArma 0 99999 250
        $Cfg.NivelArmadura = Get-Numero $uiNivelArmadura 0 99999 500
        $Cfg.Topo = [bool]$uiTopo.IsChecked
        try { Save-Config } catch { }
    })

$relogio = New-Object Windows.Threading.DispatcherTimer
$relogio.Interval = [TimeSpan]::FromSeconds(1)
$relogio.Add_Tick({ try { Update-Estado } catch { } })

Update-Lista
Update-Estado
if ($Teste) { return }
$relogio.Start()
[void]$uiBusca.Focus()
[void]$Janela.ShowDialog()
