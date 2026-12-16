#!/bin/bash
# Checks that the app reads its settings from .env.
#   bash env_test.sh 2>&1 | tee env_log.txt

step() { echo; echo "========== $1 =========="; }

wait_for_api() {
    for i in $(seq 1 60); do
        curl -s http://localhost:8000/ > /dev/null && return 0
        sleep 2
    done
    echo "API did not start"; return 1
}

if ! docker info > /dev/null 2>&1; then
    echo "Docker is not running. Open Docker Desktop and wait for 'Engine running'."
    exit 1
fi

step "1. Create .env from .env.example (only if .env doesn't exist)"
[ -f .env ] || cp .env.example .env
grep -v "^#" .env | grep -v "^$"

step "2. .env is ignored by git and docker"
git check-ignore -v .env
grep -n "^.env$" .dockerignore

step "3. Rebuild and start with env_file: .env"
docker compose up --build -d
wait_for_api

step "4. Config the backend loaded (DEBUG=true prints it on startup)"
sleep 2
docker compose logs backend | grep -A9 "=== Config ==="

step "5. Model before the change"
curl -s http://localhost:8000/; echo
curl -s http://localhost:8000/health; echo

step "6. Change MODEL_NAME in .env and restart the backend"
sed -i '' 's/^MODEL_NAME=.*/MODEL_NAME=llama3.2:3b/' .env
grep "^MODEL_NAME" .env
docker compose up -d --force-recreate backend
wait_for_api
curl -s http://localhost:8000/; echo
curl -s http://localhost:8000/health; echo
echo "(model_available is false because llama3.2:3b is not pulled - the point is that the app picked up the new name without a rebuild)"

step "7. Change it back and restart"
sed -i '' 's/^MODEL_NAME=.*/MODEL_NAME=llama3.2:1b/' .env
grep "^MODEL_NAME" .env
docker compose up -d --force-recreate backend
wait_for_api
curl -s http://localhost:8000/health; echo

step "8. The app still answers with the settings from .env"
curl -s -X POST http://localhost:8000/ask -H "Content-Type: application/json" \
  -d '{"question": "How do I keep values between re-runs in Streamlit?"}' | cut -c1-300; echo

step "Done"
