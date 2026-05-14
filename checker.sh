#!/usr/bin/env bash

set -u

ROOT_DIR=$(cd "$(dirname "$0")" && pwd)
PROJECT_DIR=$(cd "$ROOT_DIR/.." && pwd)
PUSH_SWAP="$ROOT_DIR/../push_swap"

if [[ -t 1 ]]; then
	C_RESET='\033[0m'
	C_BOLD='\033[1m'
	C_DIM='\033[2m'
	C_RED='\033[31m'
	C_GREEN='\033[32m'
	C_YELLOW='\033[33m'
	C_BLUE='\033[34m'
	C_MAGENTA='\033[35m'
	C_CYAN='\033[36m'
	C_WHITE='\033[37m'
else
	C_RESET=''
	C_BOLD=''
	C_DIM=''
	C_RED=''
	C_GREEN=''
	C_YELLOW=''
	C_BLUE=''
	C_MAGENTA=''
	C_CYAN=''
	C_WHITE=''
fi

color_mode()
{
	case "$1" in
		--simple)
			printf '%b' "${C_GREEN}$1${C_RESET}"
			;;
		--medium)
			printf '%b' "${C_YELLOW}$1${C_RESET}"
			;;
		--complex)
			printf '%b' "${C_MAGENTA}$1${C_RESET}"
			;;
		--adaptive)
			printf '%b' "${C_CYAN}$1${C_RESET}"
			;;
		*)
			printf '%b' "${C_BLUE}$1${C_RESET}"
			;;
	esac
}

color_ratio()
{
	local ok total

	ok=$1
	total=$2
	if [[ $ok -eq $total ]]; then
		printf '%b' "${C_GREEN}${C_BOLD}${ok}/${total}${C_RESET}"
	elif [[ $ok -gt $((total / 2)) ]]; then
		printf '%b' "${C_YELLOW}${ok}/${total}${C_RESET}"
	else
		printf '%b' "${C_RED}${C_BOLD}${ok}/${total}${C_RESET}"
	fi
}

color_perf_status()
{
	case "$1" in
		excellent)
			printf '%b' "${C_GREEN}${C_BOLD}$1${C_RESET}"
			;;
		good)
			printf '%b' "${C_CYAN}$1${C_RESET}"
			;;
		pass)
			printf '%b' "${C_YELLOW}$1${C_RESET}"
			;;
		*)
			printf '%b' "${C_RED}${C_BOLD}$1${C_RESET}"
			;;
	esac
}

pick_checker()
{
	if [[ -x "$ROOT_DIR/ubuntu_checker" ]]; then
		echo "$ROOT_DIR/ubuntu_checker"
	elif [[ -x "$ROOT_DIR/checker_os" ]]; then
		echo "$ROOT_DIR/checker_os"
	else
		echo ""
	fi
}

CHECKER=$(pick_checker)
PROFILE='normal'
DO_BUILD=1
ADVANCED=0
SELECTED_MODES=()
R10=20
R25=20
R50=10
R100=5
B250=0
B500=4
B750=0
B100=6
B1000=0

add_mode()
{
	local mode m

	mode=$1
	for m in "${SELECTED_MODES[@]}"; do
		if [[ "$m" == "$mode" ]]; then
			return
		fi
	done
	SELECTED_MODES+=("$mode")
}

print_usage()
{
	echo "Usage: ./checker.sh [modes] [options]"
	echo "Modes:   --simple --medium --complex --adaptive --all"
	echo "Options: --quick --stress --advanced --no-build --help"
}

enable_advanced_ranges()
{
	if [[ $ADVANCED -eq 0 ]]; then
		return
	fi
	if [[ "$PROFILE" == 'quick' ]]; then
		B750=1
		B1000=1
	elif [[ "$PROFILE" == 'stress' ]]; then
		R250=12
		R500=6
		B750=4
		B1000=3
	else
		R250=6
		R500=3
		B750=2
		B1000=2
	fi
}

set_profile_values()
{
	if [[ "$PROFILE" == 'quick' ]]; then
		R10=5
		R25=5
		R50=3
		R100=0
		B100=2
		B500=1
		B1000=0
	elif [[ "$PROFILE" == 'stress' ]]; then
		R10=40
		R25=40
		R50=25
		R100=15
		B100=10
		B500=6
		B1000=3
	else
		R10=20
		R25=20
		R50=10
		R100=5
		B100=6
		B500=4
		B1000=0
	fi
}

parse_cli()
{
	local arg

	for arg in "$@"; do
		case "$arg" in
			--simple|--medium|--complex|--adaptive)
				add_mode "$arg"
				;;
			--all)
				add_mode '--simple'
				add_mode '--medium'
				add_mode '--complex'
				add_mode '--adaptive'
				;;
			--quick)
				PROFILE='quick'
				;;
			--stress)
				PROFILE='stress'
				;;
			--advanced)
				ADVANCED=1
				;;
			--no-build)
				DO_BUILD=0
				;;
			--help|-h)
				print_usage
				exit 0
				;;
			*)
				echo "Unknown option: $arg"
				print_usage
				exit 1
				;;
		esac
	done
	if [[ ${#SELECTED_MODES[@]} -eq 0 ]]; then
		add_mode '--simple'
		add_mode '--medium'
		add_mode '--complex'
	fi
	set_profile_values
	enable_advanced_ranges
}

run_checker()
{
	local args ops

	args=$1
	ops=$2
	if [[ -z "$ops" ]]; then
		"$CHECKER" $args < /dev/null
		return $?
	fi
	printf '%s\n' "$ops" | "$CHECKER" $args
}

run_error_case()
{
	local mode label args out status compact

	mode=$1
	label=$2
	args=$3
	compact=${4:-0}
	out=$($PUSH_SWAP "$mode" $args 2>&1)
	status=$?
	if [[ $status -ne 0 && "$out" == *"Error"* ]]; then
		if [[ $compact -eq 0 ]]; then
			printf '%b[OK]%b   %b%-8s%b %-18s %berror handled%b\n' \
				"${C_GREEN}${C_BOLD}" "$C_RESET" "$C_BLUE" "$mode" "$C_RESET" \
				"$label" "$C_DIM" "$C_RESET"
		fi
		return 0
	fi
	printf '%b[FAIL]%b %b%-8s%b %-18s status=%s output=%s\n' \
		"${C_RED}${C_BOLD}" "$C_RESET" "$C_BLUE" "$mode" "$C_RESET" \
		"$label" "$status" "$out"
	return 1
}

print_header()
{
	printf '\n%b%s%b\n' "$C_DIM" '------------------------------------------------------------' "$C_RESET"
	printf '%b[%s]%b\n' "${C_CYAN}${C_BOLD}" "$1" "$C_RESET"
}

random_args()
{
	local size max_value

	size=$1
	max_value=$((size * 100))
	shuf -i 1-"$max_value" -n "$size" | tr '\n' ' '
}

run_case()
{
	local mode label args ops result op_count compact

	mode=$1
	label=$2
	args=$3
	compact=${4:-0}
	ops=$($PUSH_SWAP "$mode" $args)
	result=$(run_checker "$args" "$ops")
	op_count=$(printf '%s\n' "$ops" | sed '/^$/d' | wc -l)
	if [[ "$result" == "OK" ]]; then
		if [[ $compact -eq 0 ]]; then
			printf '%b[OK]%b   %b%-8s%b %-18s %bops=%s%b\n' \
				"${C_GREEN}${C_BOLD}" "$C_RESET" "$C_BLUE" "$mode" "$C_RESET" \
				"$label" "$C_DIM" "$op_count" "$C_RESET"
		fi
		return 0
	fi
	printf '%b[FAIL]%b %b%-8s%b %-18s checker=%s\n' \
		"${C_RED}${C_BOLD}" "$C_RESET" "$C_BLUE" "$mode" "$C_RESET" \
		"$label" "$result"
	return 1
}

run_random_series()
{
	local mode size rounds round args failures passed m ratio

	mode=$1
	size=$2
	rounds=$3
	failures=0
	passed=0
	round=1
	while [[ $round -le $rounds ]]; do
		args=$(random_args "$size")
		if ! run_case "$mode" "random-$size#$round" "$args" 1; then
			failures=$((failures + 1))
		else
			passed=$((passed + 1))
		fi
		round=$((round + 1))
	done
	m=$(color_mode "$mode")
	ratio=$(color_ratio "$passed" "$rounds")
	printf '%bRND%b  %-20b size=%-4s ok=%b\n' \
		"${C_MAGENTA}${C_BOLD}" "$C_RESET" "$m" "$size" "$ratio"
	return $failures
}

run_fixed_suite()
{
	local mode passed total idx m ratio

	mode=$1
	passed=0
	total=${#FIXED_LABELS[@]}
	idx=0
	while [[ $idx -lt $total ]]; do
		if run_case "$mode" "${FIXED_LABELS[$idx]}" "${FIXED_VALUES[$idx]}" 1; then
			passed=$((passed + 1))
		fi
		idx=$((idx + 1))
	done
	m=$(color_mode "$mode")
	ratio=$(color_ratio "$passed" "$total")
	printf '%bFIX%b  %-20b ok=%b\n' \
		"${C_CYAN}${C_BOLD}" "$C_RESET" "$m" "$ratio"
	return $((total - passed))
}

run_error_suite()
{
	local mode passed total idx m ratio

	mode=$1
	passed=0
	total=${#INVALID_LABELS[@]}
	idx=0
	while [[ $idx -lt $total ]]; do
		if run_error_case "$mode" "${INVALID_LABELS[$idx]}" "${INVALID_VALUES[$idx]}" 1; then
			passed=$((passed + 1))
		fi
		idx=$((idx + 1))
	done
	m=$(color_mode "$mode")
	ratio=$(color_ratio "$passed" "$total")
	printf '%bERR%b  %-20b ok=%b\n' \
		"${C_RED}${C_BOLD}" "$C_RESET" "$m" "$ratio"
	return $((total - passed))
}

benchmark_once()
{
	local mode size args ops op_count result

	mode=$1
	size=$2
	args=$(random_args "$size")
	ops=$($PUSH_SWAP "$mode" $args)
	result=$(run_checker "$args" "$ops")
	op_count=$(printf '%s\n' "$ops" | sed '/^$/d' | wc -l)
	printf '%s;%s\n' "$result" "$op_count"
}

print_perf_label()
{
	local size op_count

	size=$1
	op_count=$2
	if [[ $size -eq 100 ]]; then
		if [[ $op_count -lt 700 ]]; then
			echo 'excellent'
		elif [[ $op_count -lt 1500 ]]; then
			echo 'good'
		elif [[ $op_count -lt 2000 ]]; then
			echo 'pass'
		else
			echo 'fail'
		fi
	elif [[ $size -eq 500 ]]; then
		if [[ $op_count -lt 5500 ]]; then
			echo 'excellent'
		elif [[ $op_count -lt 8000 ]]; then
			echo 'good'
		elif [[ $op_count -lt 12000 ]]; then
			echo 'pass'
		else
			echo 'fail'
		fi
	else
		if [[ $op_count -lt 11000 ]]; then
			echo 'excellent'
		elif [[ $op_count -lt 16000 ]]; then
			echo 'good'
		elif [[ $op_count -lt 22000 ]]; then
			echo 'pass'
		else
			echo 'fail'
		fi
	fi
}

run_benchmarks()
{
	local mode size rounds round data result op_count total max status status_colored m

	mode=$1
	size=$2
	rounds=$3
	total=0
	max=0
	round=1
	while [[ $round -le $rounds ]]; do
		data=$(benchmark_once "$mode" "$size")
		result=${data%%;*}
		op_count=${data##*;}
		if [[ "$result" != "OK" ]]; then
			printf '%b[FAIL]%b %b%-8s%b bench-%-3s round=%s checker=%s\n' \
				"${C_RED}${C_BOLD}" "$C_RESET" "$C_BLUE" "$mode" "$C_RESET" \
				"$size" "$round" "$result"
			return 1
		fi
		total=$((total + op_count))
		if [[ $op_count -gt $max ]]; then
			max=$op_count
		fi
		round=$((round + 1))
	done
	status=$(print_perf_label "$size" "$max")
	status_colored=$(color_perf_status "$status")
	m=$(color_mode "$mode")
	printf '%bBNCH%b %-20b %bsize=%-4s%b %bavg=%-6s%b %bmax=%-6s%b %b%s%b\n' \
		"${C_BLUE}${C_BOLD}" "$C_RESET" "$m" "$C_DIM" "$size" "$C_RESET" \
		"$C_DIM" "$((total / rounds))" "$C_RESET" "$C_DIM" "$max" "$C_RESET" \
		"${C_WHITE}${C_DIM}" "$status_colored" "$C_RESET"
	[[ "$status" != 'fail' ]]
}

FIXED_LABELS=()
FIXED_VALUES=()
INVALID_LABELS=()
INVALID_VALUES=()

main()
{
	local failures mode

	failures=0
	parse_cli "$@"
	if [[ $DO_BUILD -eq 1 ]]; then
		if ! make -C "$PROJECT_DIR" fclean > /dev/null 2>&1; then
			printf '%bBuild error:%b make fclean failed\n' "${C_RED}${C_BOLD}" "$C_RESET"
			return 1
		fi
		if ! make -C "$PROJECT_DIR" > /dev/null 2>&1; then
			printf '%bBuild error:%b make failed\n' "${C_RED}${C_BOLD}" "$C_RESET"
			return 1
		fi
	fi
	if [[ ! -x "$PUSH_SWAP" ]]; then
		printf '%bError:%b push_swap not found or not executable: %s\n' \
			"${C_RED}${C_BOLD}" "$C_RESET" "$PUSH_SWAP"
		return 1
	fi
	if [[ -z "$CHECKER" ]]; then
		printf '%bError:%b checker not found (ubuntu_checker or checker_os)\n' \
			"${C_RED}${C_BOLD}" "$C_RESET"
		return 1
	fi
	printf '%bPUSH_SWAP CHECKER%b  %bprofile=%s%b' \
		"${C_BOLD}${C_CYAN}" "$C_RESET" "${C_DIM}${C_WHITE}" "$PROFILE" "$C_RESET"
	if [[ $ADVANCED -eq 1 ]]; then
		printf ' %badvanced=on%b' "${C_MAGENTA}${C_BOLD}" "$C_RESET"
	fi
	printf '\n%bModes:%b %s\n' "$C_DIM" "$C_RESET" "${SELECTED_MODES[*]}"
	FIXED_LABELS=('sorted-3' 'reverse-3' 'mixed-5' 'negatives-5' 'zeros-6' 'near-sorted-8' 'extremes-4')
	FIXED_VALUES=('1 2 3' '3 2 1' '2 5 1 4 3' '-3 -1 -2 -5 -4' '0 -1 1 -2 2 3' \
		'1 2 3 5 4 6 7 8' '-2147483648 2147483647 0 -1')
	INVALID_LABELS=('duplicate' 'overflow+' 'overflow-' 'alpha' 'bad-sign' 'huge-token' 'tail-sign')
	INVALID_VALUES=('3 1 2 1' '2147483648 1 2' '-2147483649 1 2' '1 a 2' '--1 2 3' \
		'99999999999999999999 1 2' '1 2 3+')

	print_header 'Fixed tests'
	for mode in "${SELECTED_MODES[@]}"; do
		run_fixed_suite "$mode" || failures=$((failures + $?))
	done
	print_header 'Random correctness'
	for mode in "${SELECTED_MODES[@]}"; do
		if [[ $R10 -gt 0 ]]; then
			run_random_series "$mode" 10 "$R10" || failures=$((failures + $?))
		fi
		if [[ $R25 -gt 0 ]]; then
			run_random_series "$mode" 25 "$R25" || failures=$((failures + $?))
		fi
		if [[ $R50 -gt 0 ]]; then
			run_random_series "$mode" 50 "$R50" || failures=$((failures + $?))
		fi
		if [[ $R100 -gt 0 ]]; then
			run_random_series "$mode" 100 "$R100" || failures=$((failures + $?))
		fi
		if [[ ${R250:-0} -gt 0 ]]; then
			run_random_series "$mode" 250 "$R250" || failures=$((failures + $?))
		fi
		if [[ ${R500:-0} -gt 0 ]]; then
			run_random_series "$mode" 500 "$R500" || failures=$((failures + $?))
		fi
	done
	print_header 'Robustness tests'
	for mode in "${SELECTED_MODES[@]}"; do
		run_error_suite "$mode" || failures=$((failures + $?))
	done
	print_header 'Performance benchmarks'
	for mode in "${SELECTED_MODES[@]}"; do
		if [[ $B100 -gt 0 ]]; then
			run_benchmarks "$mode" 100 "$B100" || failures=$((failures + 1))
		fi
		if [[ $B500 -gt 0 ]]; then
			run_benchmarks "$mode" 500 "$B500" || failures=$((failures + 1))
		fi
		if [[ $B750 -gt 0 ]]; then
			run_benchmarks "$mode" 750 "$B750" || failures=$((failures + 1))
		fi
		if [[ $B1000 -gt 0 ]]; then
			run_benchmarks "$mode" 1000 "$B1000" || failures=$((failures + 1))
		fi
	done
	print_header 'Summary'
	if [[ $failures -eq 0 ]]; then
		printf '%bRESULT%b %bPASS%b\n' "${C_GREEN}${C_BOLD}" "$C_RESET" "${C_GREEN}${C_BOLD}" "$C_RESET"
		return 0
	fi
	printf '%bRESULT%b %bFAIL%b  %bissues=%s%b\n' \
		"${C_RED}${C_BOLD}" "$C_RESET" "${C_RED}${C_BOLD}" "$C_RESET" \
		"$C_DIM" "$failures" "$C_RESET"
	return 1
}

main "$@"
