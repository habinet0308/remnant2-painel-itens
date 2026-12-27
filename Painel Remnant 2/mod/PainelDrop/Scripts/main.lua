-- PainelDrop: recebe pedidos do painel (arquivo comandos.txt) e executa no jogo.
-- Formato de cada linha:
--   summon|<classe>|<copias>|<quantidade>|<nivel ou ->
--   trait|<classe>
--   cancelar
local UEHelpers = require("UEHelpers")

local PASTA = "Mods/PainelDrop/"
local ENTRADA = PASTA .. "comandos.txt"
local LENDO = PASTA .. "lendo.txt"
local STATUS = PASTA .. "status.txt"

local INTERVALO_MS = 200
local MAX_FILA = 2000

local fila = {}
local ocupado = false
local feitos, erros = 0, 0
local ultima = "Mod carregado"
local ticks = 0

-- Quando preenchido, o proximo item criado recebe esta quantidade/nivel.
local ajuste = nil
-- Itens criados durante o summon atual, para conferir o nivel antes de terminar.
local criados = {}

NotifyOnNewObject("/Script/GunfireRuntime.ItemInstanceData", function(item)
    if not ajuste then return end
    if ajuste.quantidade then item.Quantity = ajuste.quantidade end
    if ajuste.nivel then item.Level = ajuste.nivel end
    criados[#criados + 1] = item
end)

-- O jogo pode trocar o nivel logo depois de criar o item; aplica de novo e registra.
local function conferirNivel(classe, nivel)
    local nome = classe:match("([%w_]+)_C$") or classe
    if #criados == 0 then
        print(string.format("[PainelDrop] NIVEL %s: nenhum item detectado\n", nome))
    end
    for _, item in ipairs(criados) do
        if item:IsValid() then
            local antes = item.Level
            if antes ~= nivel then item.Level = nivel end
            print(string.format("[PainelDrop] NIVEL %s: pedido %s, estava %s, ficou %s\n",
                nome, tostring(nivel), tostring(antes), tostring(item.Level)))
        end
    end
end

-- O primeiro ExecuteInGameThread faz o UE4SS desviar a funcao ProcessEvent do jogo.
-- Feito pelo LoopAsync (outra thread), o jogo podia chamar a funcao no meio da troca
-- e cair ("Fatal Error!", chamada ao endereco 0). ClientRestart roda na thread do
-- proprio jogo, entao a troca feita aqui nao concorre com ele.
local iniciado = false
local preparado = false
RegisterHook("/Script/Engine.PlayerController:ClientRestart", function()
    if iniciado then return end
    iniciado = true
    ExecuteInGameThread(function()
        preparado = true
        ultima = "Pronto para dropar"
        print("[PainelDrop] ligacao preparada\n")
    end)
end)

local function limitar(texto, minimo, maximo, padrao)
    local n = math.tointeger(tonumber(texto))
    if not n then return padrao end
    if n < minimo then return minimo end
    if n > maximo then return maximo end
    return n
end

local function classeValida(classe)
    if not classe then return false end
    return classe:match("^/Game/[%w_/%-]+%.[%w_]+_C$") ~= nil
        or classe:match("^[%w_]+_C$") ~= nil
end

-- Transforma uma linha do arquivo em pedido. Linhas fora do formato sao ignoradas.
local function interpretar(linha)
    local p = {}
    for campo in linha:gmatch("[^|\r\n]+") do p[#p + 1] = campo end

    if p[1] == "cancelar" then return { tipo = "cancelar" } end
    if not classeValida(p[2]) then return nil end

    if p[1] == "trait" then return { tipo = "trait", classe = p[2], copias = 1 } end
    if p[1] == "summon" then
        local quantidade = limitar(p[4], 1, 999999, 1)
        return {
            tipo = "summon",
            classe = p[2],
            copias = limitar(p[3], 1, 50, 1),
            quantidade = quantidade > 1 and quantidade or nil,
            -- O jogo guarda o nivel em 1 byte: acima de 255 o numero daria a volta (500 viraria 244).
            nivel = p[5] ~= "-" and limitar(p[5], 0, 255, nil) or nil,
        }
    end
    return nil
end

local function lerEntrada()
    -- Renomear primeiro evita ler um arquivo que o painel ainda esta escrevendo.
    if not os.rename(ENTRADA, LENDO) then return end
    local arquivo = io.open(LENDO, "r")
    if arquivo then
        for linha in arquivo:lines() do
            local pedido = interpretar(linha)
            if pedido then
                if pedido.tipo == "cancelar" then
                    fila = {}
                    ultima = "Fila cancelada"
                elseif #fila < MAX_FILA then
                    -- Uma entrada por copia, para o jogo nao travar com muitas de uma vez.
                    for _ = 1, pedido.copias do fila[#fila + 1] = pedido end
                end
            end
        end
        arquivo:close()
    end
    os.remove(LENDO)
end

local function executar(pedido)
    local jogador = UEHelpers.GetPlayerController()
    if not jogador or not jogador:IsValid() or not jogador.Pawn:IsValid() then
        error("sem personagem")
    end
    local sistema = UEHelpers.GetKismetSystemLibrary(true)

    if pedido.tipo == "trait" then
        sistema:ExecuteConsoleCommand(jogador, "AddTrait " .. pedido.classe, jogador)
        return
    end

    LoadAsset(pedido.classe)
    if pedido.quantidade or pedido.nivel then
        ajuste = { quantidade = pedido.quantidade or 1, nivel = pedido.nivel }
    end
    criados = {}
    sistema:ExecuteConsoleCommand(jogador, "summon " .. pedido.classe, jogador)
    -- Uma falha na conferencia nao pode contar como drop perdido.
    if pedido.nivel then pcall(conferirNivel, pedido.classe, pedido.nivel) end
    criados = {}
end

local function escreverStatus()
    local arquivo = io.open(STATUS, "w")
    if not arquivo then return end
    arquivo:write(string.format("%d|%d|%d|%s", feitos, erros, #fila, ultima))
    arquivo:close()
end

-- Restos de uma sessao anterior nao devem ser executados ao abrir o jogo.
os.remove(ENTRADA)
os.remove(LENDO)
escreverStatus()

LoopAsync(INTERVALO_MS, function()
    lerEntrada()

    -- Antes do preparo nada e enviado; o pedido e descartado para nao cair de surpresa depois.
    if #fila > 0 and not preparado then
        fila = {}
        ultima = "Entre no mundo com o personagem primeiro"
    end

    if #fila > 0 and not ocupado then
        ocupado = true
        local pedido = table.remove(fila, 1)
        ExecuteInGameThread(function()
            local ok, erro = pcall(executar, pedido)
            ajuste = nil
            local nome = pedido.classe:match("([%w_]+)_C$") or pedido.classe
            if ok then
                feitos = feitos + 1
                ultima = "Enviado: " .. nome
            else
                erros = erros + 1
                if tostring(erro):find("sem personagem") or tostring(erro):find("PlayerController") then
                    fila = {}
                    ultima = "Entre no mundo com o personagem primeiro"
                else
                    ultima = "Falhou: " .. nome
                    print("[PainelDrop] " .. tostring(erro) .. "\n")
                end
            end
            ocupado = false
        end)
    end

    ticks = ticks + 1
    if ticks % 5 == 0 then escreverStatus() end
    return false
end)

print("[PainelDrop] pronto\n")
