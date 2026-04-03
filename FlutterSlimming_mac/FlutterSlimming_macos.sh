#!/bin/bash

param_project_path=""
param_config_path=""
param_threshold_kb=40
param_delete_unused=true
param_output_dir="./output"
param_image_dir="assets/images/"
param_dry_run=false
param_valid_extensions=(".png" ".jpg" ".jpeg")

while [[ $# -gt 0 ]]; do
    case $1 in
        -ProjectPath) param_project_path="$2"; shift 2 ;;
        -ConfigPath) param_config_path="$2"; shift 2 ;;
        -ThresholdKB) param_threshold_kb="$2"; shift 2 ;;
        -DeleteUnused) param_delete_unused="$2"; shift 2 ;;
        -OutputDir) param_output_dir="$2"; shift 2 ;;
        -ImageDir) param_image_dir="$2"; shift 2 ;;
        -DryRun) param_dry_run="$2"; shift 2 ;;
        -ValidExtensions) IFS=',' read -ra param_valid_extensions <<< "$2"; shift 2 ;;
        *) shift ;;
    esac
done

load_json_file() {
    cat "$1" | python3 -c "import sys, json; print(json.load(sys.stdin))" 2>/dev/null
}

ensure_directory() {
    mkdir -p "$1"
}

config_content=$(cat "$param_config_path")
platforms=$(echo "$config_content" | python3 -c "import sys, json; d=json.load(sys.stdin); print('\n'.join(d.get('platforms', [])))" 2>/dev/null)
macos_host_req=$(echo "$config_content" | python3 -c "import sys, json; d=json.load(sys.stdin); print('\n'.join(d.get('macos_host_required', [])))" 2>/dev/null)
windows_req=$(echo "$config_content" | python3 -c "import sys, json; d=json.load(sys.stdin); print('\n'.join(d.get('windows_installer_required', [])))" 2>/dev/null)
ipa_req=$(echo "$config_content" | python3 -c "import sys, json; d=json.load(sys.stdin); print('\n'.join(d.get('ipa_required', [])))" 2>/dev/null)

cd "$param_project_path"
dart run flutter_assets_cleaner

full_path="$param_project_path/$param_image_dir"
threshold_bytes=$((param_threshold_kb * 1024))

find "$full_path" -type f -size +"$threshold_bytes"c | while read -r file; do
    extension=".${file##*.}"
    extension_lower=$(echo "$extension" | tr '[:upper:]' '[:lower:]')
    
    valid=false
    for ext in "${param_valid_extensions[@]}"; do
        if [[ "$extension_lower" == "$ext" ]]; then
            valid=true
            break
        fi
    done
    
    if [[ "$valid" == "true" ]]; then
        webp_path="${file%.*}.webp"
        if [[ "$param_dry_run" == "false" ]]; then
            cwebp -q 70 "$file" -o "$webp_path"
            rm -f "$file"
        fi
    fi
done

for p in $platforms; do
    case $p in
        apk)
            flutter build apk --release --obfuscate --split-debug-info=./debug-info --tree-shake-icons
            ;;
        ipa)
            flutter build ios --release --obfuscate --split-debug-info=./debug-info --tree-shake-icons
            ;;
        windows)
            flutter build windows --release
            ;;
        macos)
            flutter build macos --release
            ;;
    esac
done