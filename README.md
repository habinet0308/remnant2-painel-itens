# Painel de Itens para Remnant 2

Painel para Windows que dropa itens no **Remnant 2** com um clique, sem abrir o console e sem sair do jogo. Também traz as listas de comandos prontas para copiar, em TXT e PDF.

![Painel com as abas de armas](imagens/painel.png)

> **Só para PC (Steam).** Use por sua conta e risco: faça uma cópia do save antes, prefira jogar solo e evite os itens da aba **Missão**, que podem bagunçar o progresso. Projeto de fã, sem ligação com os criadores do jogo.

## O que tem aqui

| Pasta | Conteúdo |
|---|---|
| `Painel Remnant 2` | O painel e o mod `PainelDrop`, que liga o painel ao jogo |
| `Mod do console` | O arquivo `Mod do console.zip`, com tudo o que vai na pasta do jogo |
| `Listas` | Comandos prontos para colar no console, em TXT e PDF |

O painel tem 944 itens separados em abas: armas curtas, longas e corpo a corpo, armaduras, arquétipos, anéis, amuletos, relíquias, fragmentos, mutadores, características, materiais, consumíveis, munição e missão.

## O que você precisa

- Windows 10 ou 11
- Remnant 2 da Steam

Todos os arquivos necessários estão aqui no repositório.

## Tutorial

### 1. Baixar tudo

1. Nesta página, clique em **Code > Download ZIP**.
2. Antes de extrair, clique com o botão direito no ZIP, abra **Propriedades**, marque **Desbloquear** (se aparecer) e confirme.
3. Extraia em uma pasta sua, como Documentos. **Não** extraia dentro da pasta do jogo.

### 2. Colocar o mod na pasta do jogo

1. Feche o jogo.
2. Abra a pasta do jogo. Na Steam: botão direito em **Remnant 2 > Gerenciar > Ver arquivos locais**.
3. Entre em `Remnant2`, depois em `Binaries`, depois em `Win64`. O caminho costuma ser:

   ```text
   C:\Program Files (x86)\Steam\steamapps\common\Remnant2\Remnant2\Binaries\Win64
   ```

4. Na pasta que você baixou, abra `Mod do console` e depois `Mod do console.zip`.
5. Selecione **tudo o que está dentro do zip** e copie para a pasta `Win64`. Se já tiver outros mods em UE4SS, guarde uma cópia da pasta `Mods` antes de substituir.

No final, deve ficar assim:

```text
Win64
├── Remnant2-Win64-Shipping.exe   (já existia)
├── dwmapi.dll
├── UE4SS.dll
├── UE4SS-settings.ini
└── Mods
    ├── ConsoleCommandsMod
    ├── ConsoleEnablerMod
    ├── PainelDrop
    ├── SummonableTraits
    └── ...
```

6. Abra o jogo, entre no mundo e aperte **F10**. Se o console abrir, deu certo. Aperte F10 de novo até ele fechar.

### 3. Abrir o painel

1. Com o jogo aberto e o personagem no mundo, abra a pasta `Painel Remnant 2` e dê dois cliques em `Abrir Painel.cmd`.
2. Quando a luz ficar **verde** e aparecer **Pronto para dropar**, clique em **Dropar**.

A ligação entre o painel e o jogo (`PainelDrop`) já vem dentro do zip. Se o botão **Instalar no jogo** aparecer no painel, feche o jogo, clique nele e abra o jogo de novo.

<details>
<summary>Instalar só a ligação do painel, à mão</summary>

Para quem já tem o mod do console funcionando:

1. Copie a pasta `Painel Remnant 2\mod\PainelDrop` para dentro de `Win64\Mods`.
2. Dentro dela, crie um arquivo vazio chamado `enabled.txt`. Confira se não ficou `enabled.txt.txt`.

```text
Win64\Mods\PainelDrop
├── enabled.txt
└── Scripts
    └── main.lua
```

</details>

### 4. Usar no dia a dia

1. Abra o jogo e entre no mundo.
2. Abra o `Abrir Painel.cmd`.
3. Espere a luz verde e clique em **Dropar**.

| Campo | O que faz |
|---|---|
| Nível das armas | Nível pedido para as armas (padrão 250, máximo 255) |
| Nível das armaduras | Nível pedido para as armaduras (acima de 255, o mod usa 255) |
| Cópias | Quantas vezes o item cai |
| Quantidade | Quantidade por item; vale para materiais, consumíveis e munição |

A busca usa o nome em inglês. A estrela guarda o item nos **Favoritos**, e **Parar fila** cancela o que ainda não caiu.

## Usar só as listas, sem o painel

1. Abra um arquivo da pasta `Listas` e copie um comando, inclusive o `|` do final.
2. No jogo, aperte **F10**, cole com **Ctrl+V** e aperte **Enter**.

O formato é `summon <item> <cópias> <quantidade> <nível>|`. Exemplo:

```text
summon /Game/World_Base/Items/Weapons/HandGuns/Special/Enigma/Weapon_Enigma.Weapon_Enigma_C 1 1 250|
```

| Lista | Conteúdo |
|---|---|
| Lista completa | 784 comandos: armas, armaduras, anéis, amuletos e mais |
| Armas +250 | 112 armas |
| Armaduras +500 | 120 peças |
| Arquetipos | Material dos 14 arquétipos, para levar ao Wallace |
| Arquetipos direto | Os 14 engramas já prontos |

Prefira o TXT para copiar muitos comandos: alguns leitores de PDF bagunçam as quebras de linha.

## Problemas comuns

**A luz está vermelha ou amarela.** Feche e abra o jogo de novo. O mod só carrega quando o jogo abre.

**"Não achei o Remnant 2 com o mod do console instalado".** Falta o passo 2, ou o jogo não é o da Steam. O painel só procura a versão da Steam.

**Aparece "Entre no mundo com o personagem primeiro".** O painel não dropa no menu.

**A arma especial veio com metade do nível.** É ajuste do próprio jogo na hora de pegar a arma. Pedindo 250, algumas especiais ficam com 125.

**A armadura não mudou com o nível.** Armadura não tem melhoria no Remnant 2, então o nível provavelmente não faz diferença.

**Aparece "Fatal Error!" no jogo.** É o UE4SS avisando de uma falha. Feche e abra o jogo de novo. Se continuar, uma atualização do jogo pode ter quebrado o mod do console.

**Um item não cai.** Alguns comandos vieram incompletos na lista original e podem falhar: Light Extract, Numbing Agent, Mythril Alloy, Alien Alloy e Ancient Alloy.

## Desinstalar

Feche o jogo e apague a pasta `Win64\Mods\PainelDrop`. O mod do console continua funcionando. Para tirar o mod inteiro, apague de `Win64` os itens que vieram do zip: `dwmapi.dll`, `UE4SS.dll`, `UE4SS-settings.ini` e a pasta `Mods`.

## Como funciona

O painel é uma janela em PowerShell (`Painel.ps1`). Ele escreve os pedidos em um arquivo de texto, e o `main.lua`, carregado pelo UE4SS, lê esse arquivo e cria o item dentro do jogo. Nada é enviado para a internet.

## Créditos

- Listas de itens originais e pacote do console: Rubão Games
- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS), que permite rodar mods em Lua no jogo (licença MIT, incluída na pasta `Mod do console`)
- Separação das armas por tipo conferida com o [Remnant 2 Toolkit](https://github.com/joshpayette/remnant2-toolkit)

Os mods de terceiros pertencem aos seus autores. Se você é autor de algum deles e quer que seja retirado, abra uma **Issue**.
