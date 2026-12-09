#!/usr/bin/env bash
# Roda todos os testes headless do Bodycam. Uso: GODOT=/caminho/do/godot bash tests/rodar_testes.sh [pasta_de_logs]
# Passa só se cada teste sair com 0 e nenhum log tiver "SCRIPT ERROR" ou "Parse Error".
set -u
PROJETO="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
LOGS="${1:-$PROJETO/build/testes_logs}"
mkdir -p "$LOGS"
rm -f "$LOGS"/*.log

TESTES=(
	teste_arma
	teste_troca_arma
	teste_recuo
	teste_som
	teste_combate
	teste_bodycam
	teste_bordas
	teste_campo
	teste_partida
	teste_modo_livre
	teste_toque
	teste_bracos
	teste_soldado
	teste_hud
	teste_realismo
	teste_mira
	teste_mira_real
	teste_acustica
	teste_eco
	teste_projeteis
	teste_mapa
	teste_linha_de_frente
	teste_morte
	teste_corpo_bot
	teste_galeria_animacoes
	teste_movimento_arma
	teste_bodyframe_realismo
	teste_bodyframe_jogo
	teste_lobby
)

FALHAS=0
for t in "${TESTES[@]}"; do
	timeout 300 "$GODOT" --headless --path "$PROJETO" -s "res://tests/$t.gd" > "$LOGS/$t.log" 2>&1
	rc=$?
	total=$(grep -c "^OK" "$LOGS/$t.log")
	if [ "$rc" -eq 0 ]; then
		echo "PASSOU  $t  ($total verificações OK)"
	else
		echo "FALHOU  $t  (saída $rc)"
		FALHAS=$((FALHAS + 1))
	fi
done

ERROS=$(grep -l "SCRIPT ERROR\|Parse Error\|SHADER ERROR\|ERROR: Shader" "$LOGS"/*.log 2>/dev/null | wc -l)
echo "--- logs com erro de script: $ERROS"

if [ "$FALHAS" -eq 0 ] && [ "$ERROS" -eq 0 ]; then
	echo "BODYCAM: TODOS OS TESTES PASSARAM"
	exit 0
fi
echo "BODYCAM: HÁ FALHAS (ver $LOGS)"
exit 1
