#!/bin/bash
# Qwen3 1.7B 4bit DWQ 모델 다운로드 스크립트
# 첫 빌드 전 실행 필요

set -e

MODEL_DIR="Scribl/Resources/MLXModel"
MODEL_ID="mlx-community/Qwen3-1.7B-4bit-DWQ"

echo "📦 Qwen3 1.7B 모델 다운로드 중... (~937MB)"

# huggingface-cli 또는 Python huggingface_hub 필요
if ! command -v python3 &> /dev/null; then
    echo "❌ Python3가 필요합니다"
    exit 1
fi

python3 -c "
from huggingface_hub import snapshot_download
snapshot_download(
    repo_id='${MODEL_ID}',
    local_dir='${MODEL_DIR}',
    allow_patterns=['*.json', '*.safetensors', '*.py', 'tokenizer*', '*.tiktoken', '*.model']
)
print('✅ 다운로드 완료')
"

echo ""
echo "모델 저장 위치: ${MODEL_DIR}"
du -sh "${MODEL_DIR}"
