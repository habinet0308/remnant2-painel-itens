-- PainelInventario: lista e remove itens do inventario a pedido do Lone Trainer.
-- Separado do PainelDrop de proposito: desligar este mod nao afeta os drops.
-- Pedido (pedido.txt), uma linha:
--   listar|<senha>
--   remover|<senha>|<id>|<classe>|<quantidade>
-- Resposta (resposta.txt):
--   <senha>|ok ou erro|<mensagem>
--   <id>|<classe>|<quantidade>|<nivel>|<slot>|<oculto 0/1>|<em uso 0/1>   (uma linha por item)
--   fim
local UEHelpers = require("UEHelpers")

local PASTA = "Mods/PainelInventario/"
local PEDIDO = PASTA .. "pedido.txt"
local LENDO = PASTA .. "lendo.txt"
local RESPOSTA = PASTA .. "resposta.txt"
local PRONTA = PASTA .. "resposta.tmp"

local ocupado = false
local resposta = nil

-- Mesmo cuidado do PainelDrop: o primeiro ExecuteInGameThread precisa sair da
-- thread do jogo, senao o UE4SS pode derrubar o jogo ao instalar o desvio.
local iniciado = false
local preparado = false
RegisterHook("/Script/Engine.PlayerController:ClientRestart", function()
    if iniciado then return end
    iniciado = true
    ExecuteInGameThread(function()
        preparado = true
        print("[PainelInventario] ligacao preparada\n")
    end)
end)

local function acharInventario()
    local jogador = UEHelpers.GetPlayerController()
    if not jogador or not jogador:IsValid() or not jogador.Character:IsValid() then
        error("sem personagem")
    end
    local caminho = jogador.Character:GetFullName():match("%S+$")
    local inventario = StaticFindObject(caminho .. ".Inventory")
    if not inventario or not inventario:IsValid() then error("inventario nao encontrado") end
    return inventario
end

-- Anota os ids dos mods e mutadores encaixados em um equipamento.
local function anotarEncaixados(instancia, encaixados)
    local function anotar(_, elemento)
        local id = elemento:get().ModItemID
        if type(id) == "number" and id > 0 then encaixados[id] = true end
    end
    if pcall(function() instancia.Mods.Mods:ForEach(anotar) end) then return true end
    return pcall(function() instancia.Mods:ForEach(anotar) end)
end

local function lerItens(inventario)
    local itens, encaixados, leuEncaixes = {}, {}, false
    inventario.Items:ForEach(function(_, elemento)
        local dado = elemento:get()
        local classe = dado.ItemBP
        if classe:IsValid() then
            local item = {
                id = dado.ID,
                classe = classe:GetFullName():match("%S+$"),
                quantidade = 1,
                nivel = 0,
                slot = dado.EquipmentSlotIndex,
                oculto = dado.Hidden,
            }
            local instancia = dado.InstanceData
            if instancia:IsValid() then
                item.quantidade = instancia.Quantity
                item.nivel = instancia.Level
                if item.classe:find("Weapon_") and anotarEncaixados(instancia, encaixados) then leuEncaixes = true end
            end
            itens[#itens + 1] = item
        end
    end)
    for _, item in ipairs(itens) do
        -- Sem conseguir ler os encaixes, trata todo mutador como em uso.
        item.emUso = encaixados[item.id] or (not leuEncaixes and item.classe:find("MetaGem_") ~= nil)
    end
    return itens
end

local function acharItem(itens, id)
    for _, item in ipairs(itens) do if item.id == id then return item end end
    return nil
end

local function montarResposta(senha, situacao, mensagem, itens)
    local linhas = { string.format("%s|%s|%s", senha, situacao, mensagem) }
    for _, i in ipairs(itens or {}) do
        linhas[#linhas + 1] = string.format("%s|%s|%s|%s|%s|%d|%d", tostring(i.id), i.classe,
            tostring(i.quantidade), tostring(i.nivel), tostring(i.slot), i.oculto and 1 or 0, i.emUso and 1 or 0)
    end
    linhas[#linhas + 1] = "fim"
    return table.concat(linhas, "\n") .. "\n"
end

local function remover(inventario, pedido)
    local alvo = acharItem(lerItens(inventario), pedido.id)
    -- O id e a classe precisam bater: a lista do painel pode estar desatualizada.
    if not alvo or alvo.classe ~= pedido.classe then return "erro", "A lista mudou. Atualize e tente de novo." end
    if alvo.slot ~= -1 then return "erro", "Este item esta equipado." end
    if alvo.emUso then return "erro", "Este item esta encaixado em uma arma." end
    if alvo.oculto or alvo.classe:find("Quest") then return "erro", "Este item nao pode ser removido." end

    local antes = alvo.quantidade
    local quantidade = math.max(1, math.min(pedido.quantidade, antes))
    local function removeu()
        local agora = acharItem(lerItens(inventario), pedido.id)
        return not agora or agora.quantidade < antes
    end
    inventario:RemoveItemByID(pedido.id, quantidade, -1)
    if not removeu() then inventario:RemoveItemByID(pedido.id, quantidade, alvo.nivel) end
    if not removeu() then return "erro", "O jogo recusou a remocao." end
    print(string.format("[PainelInventario] removido %s x%d (id %d)\n", alvo.classe, quantidade, pedido.id))
    return "ok", "Removido"
end

local function atender(pedido)
    local inventario = acharInventario()
    local situacao, mensagem = "ok", "Lista atualizada"
    if pedido.tipo == "remover" then situacao, mensagem = remover(inventario, pedido) end
    return montarResposta(pedido.senha, situacao, mensagem, lerItens(inventario))
end

local function lerPedido()
    if not os.rename(PEDIDO, LENDO) then return nil end
    local arquivo = io.open(LENDO, "r")
    if not arquivo then return nil end
    local linha = arquivo:read("l") or ""
    arquivo:close()
    os.remove(LENDO)

    local p = {}
    for campo in linha:gmatch("[^|\r\n]+") do p[#p + 1] = campo end
    if not p[2] or not p[2]:match("^%w+$") then return nil end
    if p[1] == "listar" then return { tipo = "listar", senha = p[2] } end
    if p[1] == "remover" then
        local id, quantidade = math.tointeger(tonumber(p[3])), math.tointeger(tonumber(p[5]))
        if id and quantidade and p[4] then
            return { tipo = "remover", senha = p[2], id = id, classe = p[4], quantidade = quantidade }
        end
    end
    return nil
end

local function gravarResposta(texto)
    local arquivo = io.open(PRONTA, "w")
    if not arquivo then return end
    arquivo:write(texto)
    arquivo:close()
    os.remove(RESPOSTA)
    os.rename(PRONTA, RESPOSTA)
end

-- Um pedido de uma sessao anterior nunca pode remover nada ao abrir o jogo.
os.remove(PEDIDO)
os.remove(LENDO)
os.remove(RESPOSTA)

LoopAsync(300, function()
    if resposta then
        gravarResposta(resposta)
        resposta = nil
    end
    if ocupado then return false end

    local pedido = lerPedido()
    if not pedido then return false end
    if not preparado then
        resposta = montarResposta(pedido.senha, "erro", "Entre no mundo com o personagem primeiro.")
        return false
    end

    ocupado = true
    ExecuteInGameThread(function()
        local ok, resultado = pcall(atender, pedido)
        if ok then
            resposta = resultado
        else
            print("[PainelInventario] " .. tostring(resultado) .. "\n")
            local semPersonagem = tostring(resultado):find("sem personagem") or tostring(resultado):find("PlayerController")
            resposta = montarResposta(pedido.senha, "erro",
                semPersonagem and "Entre no mundo com o personagem primeiro." or "Nao consegui ler o inventario.")
        end
        ocupado = false
    end)
    return false
end)

print("[PainelInventario] pronto\n")
