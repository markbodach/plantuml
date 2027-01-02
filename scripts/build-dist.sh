#!/usr/bin/env bash
set -euo pipefail

# Build all.puml and theme-*.puml, plus generated documentation.
# All bundles in one run share a build ID; each has unique metadata globals.

# =========================================================
# Configuration
# =========================================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CORE_ENTRY="${REPO_ROOT}/src/all.puml"
THEMES_DIR="${REPO_ROOT}/src/themes"

# Preserve the existing default: write bundles to the invocation directory.
# Override DIST_DIR to specify a deployment directory explicitly.
DIST_DIR="${DIST_DIR:-.}"
mkdir -p "$DIST_DIR"
DIST_DIR="$(cd "$DIST_DIR" && pwd)"
OUTPUT_FILE="${DIST_DIR}/all.puml"

DOC_DIR="${REPO_ROOT}/docs/dist-auto-generated"
DIST_README="${DOC_DIR}/_dist-metadata.md"
DIST_TREE="${DOC_DIR}/_repository-structure.md"
DIST_DEFAULTVARS="${DOC_DIR}/_default-variables.md"
DIST_SKINPARAMS="${DOC_DIR}/_skin-params.md"
THEME_TREE_DOC="${DOC_DIR}/_themes.md"
mkdir -p "$DOC_DIR"

LAST_COMMIT="$(git -C "$REPO_ROOT" rev-parse HEAD)"
LAST_COMMIT_MESSAGE="$(git -C "$REPO_ROOT" log -1 --pretty=%B)"
BUILD_TIMESTAMP="$(date '+%Y-%m-%d %H:%M:%S %Z')"
BUILD_ID="$(date -u '+%Y%m%dT%H%M%SZ')"

# =========================================================
# Utilities
# =========================================================
bundle_identifier() {
    local bundle_type="$1" bundle_name="$2" normalized
    if [[ "$bundle_type" == "core" ]]; then
        printf 'ALL'
        return
    fi
    [[ "$bundle_type" == "theme" ]] || { echo "Unknown bundle type: $bundle_type" >&2; return 1; }
    normalized="$(printf '%s' "$bundle_name" | tr '[:lower:]' '[:upper:]' | sed -E 's/[^A-Z0-9]+/_/g; s/^_+//; s/_+$//')"
    [[ -n "$normalized" ]] || { echo "Invalid theme identifier: $bundle_name" >&2; return 1; }
    printf 'THEME_%s' "$normalized"
}

# PlantUML assignments must remain on one source line.
# Remove literal newlines and normalize quotes for compatibility with PlantUML.
escape_plantuml_string() {
    local value="$1"
    value="${value//$'\r'/ }"
    value="${value//$'\n'/ }"
    value="${value//\\/\\\\}"
    value="${value//\"/\\\"}"
    printf '%s' "$value"
}

collapse_blank_lines() {
    local file="$1"
    awk 'NF { blank=0; print; next } !blank { print; blank=1 }' "$file" > "${file}.tmp"
    mv "${file}.tmp" "$file"
}

compact_bundle() {
    local file="$1"
    awk 'NF' "$file" > "${file}.tmp"
    mv "${file}.tmp" "$file"
}

convert_readme_to_md() {
    local input_file="$1" output_file="$2"
    sed -e "s/^'[ ]\{0,\}//" -e "s/^'//" "$input_file" > "$output_file"
}

# =========================================================
# Recursive compiler
# =========================================================
compile_file() {
    local target_file="$1" depth="$2" output_file="$3" readme_file="$4" tree_file="$5"
    local current_dir line relative_include full_path indent i

    [[ -f "$target_file" ]] || { echo "Missing include: $target_file" >&2; return 1; }
    current_dir="$(dirname "$target_file")"
    echo "└──[ + $target_file"
    {
        printf "' ========================================================\n"
        printf "' FILE: %s\n" "$target_file"
        printf "' ========================================================\n\n"
    } >> "$readme_file"

    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" =~ ^[[:space:]]*\!include[[:space:]]+([^[:space:]]+) ]]; then
            relative_include="${BASH_REMATCH[1]}"
            full_path="${current_dir}/${relative_include}"
            indent=""
            for ((i=0; i<depth; i++)); do indent+="  "; done
            printf '%s└── %s\n' "$indent" "$relative_include" >> "$tree_file"
            compile_file "$full_path" "$((depth + 1))" "$output_file" "$readme_file" "$tree_file"
        elif [[ "$line" =~ ^[[:space:]]*\' ]]; then
            printf '%s\n' "$line" >> "$readme_file"
        elif [[ ! "$line" =~ ^[[:space:]]*@startuml ]] && [[ ! "$line" =~ ^[[:space:]]*@enduml ]]; then
            printf '%s\n' "$line" >> "$output_file"
        fi
    done < "$target_file"
}

# =========================================================
# Generic bundle compiler
# =========================================================
compile_bundle() {
    local entry_file="$1" output_file="$2" tree_file="$3" bundle_name="$4" bundle_type="$5"
    local bundle_id readme_file markdown_file timestamp commit message build_id

    bundle_id="$(bundle_identifier "$bundle_type" "$bundle_name")"
    readme_file="${output_file%.puml}.readme.puml"
    markdown_file="${output_file%.puml}.md"
    timestamp="$(escape_plantuml_string "$BUILD_TIMESTAMP")"
    commit="$(escape_plantuml_string "$LAST_COMMIT")"
    message="$(escape_plantuml_string "$LAST_COMMIT_MESSAGE")"
    build_id="$(escape_plantuml_string "$BUILD_ID")"

    {
        printf "' ========================================================\n"
        printf "' Combined PlantUML Library Bundle\n"
        printf "' Bundle Name: %s\n" "$bundle_name"
        printf "' Bundle Identifier: %s\n" "$bundle_id"
        printf "' Generated on: %s\n" "$BUILD_TIMESTAMP"
        printf "' Build Commit Hash: %s\n" "$LAST_COMMIT"
        printf "' ========================================================\n"
        printf '!global $MB_%s_VERSION = "%s"\n' "$bundle_id" "$timestamp"
        printf '!global $MB_%s_COMMIT = "%s"\n' "$bundle_id" "$commit"
        printf '!global $MB_%s_COMMIT_MESSAGE = "%s"\n' "$bundle_id" "$message"
        printf '!global $MB_%s_BUILD_ID = "%s"\n' "$bundle_id" "$build_id"
        if [[ "$bundle_type" == "core" ]]; then
            # Legacy globals belong ONLY to core; themes never overwrite them.
            printf '!global $MBpumlVersion = "%s"\n' "$timestamp"
            printf '!global $MBpumlCommit = "%s"\n' "$message"
        fi
        printf '\n'
    } > "$output_file"

    {
        printf "' ========================================================\n"
        printf "' Bundle Documentation\n"
        printf "' Bundle Name: %s\n" "$bundle_name"
        printf "' Generated on: %s\n" "$BUILD_TIMESTAMP"
        printf "' ========================================================\n\n"
    } > "$readme_file"
    printf '%s (Root Master)\n' "$entry_file" > "$tree_file"
    compile_file "$entry_file" 1 "$output_file" "$readme_file" "$tree_file"

    compact_bundle "$output_file"
    collapse_blank_lines "$readme_file"
    convert_readme_to_md "$readme_file" "$markdown_file"
    echo "└── Successfully compiled '$bundle_name' ($bundle_id)"
}

# =========================================================
# Core framework
# =========================================================
CORE_TREE="$(mktemp)"
trap 'rm -f "${CORE_TREE:-}" "${theme_tree:-}"' EXIT
compile_bundle "$CORE_ENTRY" "$OUTPUT_FILE" "$CORE_TREE" "Core Framework" "core"

# Keep extraction specific to core framework only.
defaultvars="$("${SCRIPT_DIR}/extract-default-variables.sh" "$OUTPUT_FILE")"
cat > "$DIST_DEFAULTVARS" <<EOF
# All Override PlantUML Variables

This list is generated from the repository's puml source code.

Use these variables before loading the repository.

\`\`\`plantuml
@startuml

$defaultvars

@enduml
\`\`\`
EOF
echo "└── Successfully parsed PlantUML default variables to '$DIST_DEFAULTVARS'"

skinparams="$("${SCRIPT_DIR}/extract-skinparams.sh" "$OUTPUT_FILE")"
cat > "$DIST_SKINPARAMS" <<EOF
# All Defined PlantUML skinparam Variables

This list is generated from the repository's puml source code.

Skin parameters can be re-initialized after including the repository.

\`\`\`plantuml
@startuml

$skinparams

@enduml
\`\`\`
EOF
echo "└── Successfully parsed PlantUML skinparam variables to '$DIST_SKINPARAMS'"

# =========================================================
# Theme bundles
# =========================================================
cat > "$THEME_TREE_DOC" <<EOF
# Theme Bundles

Generated theme distribution bundles.
EOF

if [[ -d "$THEMES_DIR" ]]; then
    echo ""
    echo "Building Theme Bundles"
    echo "======================"
    for theme_dir in "$THEMES_DIR"/*; do
        [[ -d "$theme_dir" ]] || continue
        theme_name="$(basename "$theme_dir")"
        theme_entry="${theme_dir}/index.puml"
        if [[ ! -f "$theme_entry" ]]; then
            echo "└── Skipping '$theme_name' (no index.puml)"
            continue
        fi
        theme_output="${DIST_DIR}/theme-${theme_name}.puml"
        theme_tree="$(mktemp)"
        compile_bundle "$theme_entry" "$theme_output" "$theme_tree" "$theme_name" "theme"
        tree_content="$(cat "$theme_tree")"
        cat >> "$THEME_TREE_DOC" <<EOF

---

## theme-${theme_name}.puml

\`\`\`text
$tree_content
\`\`\`
EOF
        rm -f "$theme_tree"
        theme_tree=""
    done
fi

# =========================================================
# Repository tree and distribution metadata
# =========================================================
TREE_CONTENT="$(cat "$CORE_TREE")"
cat > "$DIST_TREE" <<EOF
## 📦 Bundled Repository Tree

This tree maps out how source files were evaluated and sequenced into \`all.puml\`.

\`\`\`text
$TREE_CONTENT
\`\`\`
EOF

cat > "$DIST_README" <<EOF
# Production Distribution Bundle

Generated PlantUML distribution assets from the source include tree.

## Core Bundle

* Compiled bundle: **\`all.puml\`**

## Theme Bundles

Themes are compiled to \`theme-<theme-name>.puml\`.

## Build Metadata

* Generated on: **$BUILD_TIMESTAMP**
* Build ID (UTC): **$BUILD_ID**
* Build commit hash: **$LAST_COMMIT**
* Build commit message: **$(printf '%s' "$LAST_COMMIT_MESSAGE" | tr '\n' ' ')**

Each generated bundle publishes independent PlantUML globals:

* Core: \`\$MB_ALL_VERSION\`, \`\$MB_ALL_COMMIT\`, \`\$MB_ALL_COMMIT_MESSAGE\`, \`\$MB_ALL_BUILD_ID\`.
* Theme (e.g. OntarioHealth): \`\$MB_THEME_ONTARIOHEALTH_VERSION\`, \`\$MB_THEME_ONTARIOHEALTH_COMMIT\`, \`\$MB_THEME_ONTARIOHEALTH_COMMIT_MESSAGE\`, \`\$MB_THEME_ONTARIOHEALTH_BUILD_ID\`.
* Legacy global names \`\$MBpumlVersion\` and \`\$MBpumlCommit\` are emitted in core only.

## Usage

\`\`\`plantuml
@startuml
!define MBpuml https://markbodach.github.io/plantuml
!includeurl MBpuml/all.puml
!includeurl MBpuml/theme-ontariohealth.puml
Register_Lib_All("OntarioHealth")
Load_Lib_All()
!log CORE_BUILD=[\$MB_ALL_BUILD_ID]
!log THEME_BUILD=[\$MB_THEME_ONTARIOHEALTH_BUILD_ID]
@enduml
\`\`\`
EOF

echo "└── Successfully generated production metadata"
echo "└── Successfully generated repository tree"
echo "└── Successfully generated theme bundle documentation"
echo ""
echo "Build Completed Successfully"
