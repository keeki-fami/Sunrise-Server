#!/bin/bash
# プロジェクト外の proto（../proto）を Protos/ に同期し、サーバ用の Swift コードを生成する。
# 使い方: Sunrise-Server ディレクトリで ./scripts/generate-protos.sh
set -euo pipefail
# Homebrew の protoc / protoc-gen-swift / protoc-gen-grpc-swift-2 を使用する
export PATH="/opt/homebrew/bin:/usr/local/bin:${PATH}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROTO_SRC="${ROOT}/../proto"
PROTO_DST="${ROOT}/Protos"
GEN_DIR="${ROOT}/Sources/SunriseServerCore/Generated"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

for tool in protoc protoc-gen-swift protoc-gen-grpc-swift-2; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "error: ${tool} が見つかりません。brew install protobuf swift-protobuf protoc-gen-grpc-swift でインストールしてください。" >&2
    exit 1
  fi
done

# プロジェクト外の proto を同期する（common/ と server-client/ のみ）
for dir in common server-client; do
  mkdir -p "${PROTO_DST}/${dir}"
  # 書き込み権限を外したファイルも上書きできるよう、同期前に一時的に権限を戻す
  find "${PROTO_DST}/${dir}" -type f -name "*.proto" -exec chmod u+w {} +
  rsync -au --include="*/" --include="*.proto" --exclude="*" "${PROTO_SRC}/${dir}/" "${PROTO_DST}/${dir}/"
done
# 同期した proto は編集させないため書き込み権限を外す
find "${PROTO_DST}" -type f -name "*.proto" -exec chmod a-w {} +

# Swift コードを一時ディレクトリに生成し、内容が変わったファイルだけ反映する
mkdir -p "${GEN_DIR}"
cd "${PROTO_DST}"
protoc -I . \
  --swift_out="${TMP_DIR}" \
  --grpc-swift-2_out=Client=false,Server=true:"${TMP_DIR}" \
  common/*.proto server-client/*.proto
rsync -rc --delete "${TMP_DIR}/" "${GEN_DIR}/"
echo "Generated Swift code in ${GEN_DIR}"
