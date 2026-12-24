#!/usr/bin/env bash
set -Eeuo pipefail
tv="${1:?Informe a TV no formato IP:porta}"
work_dir=$(mktemp -d)
trap 'rm -rf -- "$work_dir"' EXIT
release='https://github.com/itps10/cleanyourtv/releases/download/aurora-cinema-dark-tv-v2/Aurora_Philco_Dark_TV_V2.zip'
echo 'Baixando o Aurora Dark TV com o novo contraste...'
curl -fL --retry 2 --connect-timeout 15 --max-time 120 "$release" -o "$work_dir/aurora.zip"
unzip -q "$work_dir/aurora.zip" -d "$work_dir"
bash "$work_dir/Aurora_Philco_Dark_TV_V2/instalar.sh" "$tv"
