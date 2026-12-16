#!/bin/bash
# Starts the backend + Ollama stack, tests it, and checks that data survives a restart.
#   bash compose_test.sh 2>&1 | tee compose_log.txt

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

# free port 8000 from the single-container version
docker rm -f rag-api > /dev/null 2>&1

step "1. docker compose up --build"
docker compose up --build -d
wait_for_api
docker compose ps

step "2. Pull the model into the Ollama container (first time only, about 1.3 GB)"
docker compose exec ollama ollama pull llama3.2:1b
docker compose exec ollama ollama list

step "3. GET / (root endpoint)"
curl -s http://localhost:8000/; echo

step "4. GET /health"
curl -s http://localhost:8000/health; echo

step "5. POST /ingest"
curl -s -X POST http://localhost:8000/ingest; echo

step "6. POST /ask"
curl -s -X POST http://localhost:8000/ask -H "Content-Type: application/json" \
  -d '{"question": "What does a JOIN do in SQL?"}'; echo

step "7. Document count before restart"
curl -s http://localhost:8000/stats; echo

step "8. docker compose down (containers removed, volumes kept)"
docker compose down
docker volume ls | grep -E "chroma_data|ollama_models"

step "9. docker compose up again (no ingest this time)"
docker compose up -d
wait_for_api

step "10. Document count after restart"
curl -s http://localhost:8000/stats; echo
curl -s http://localhost:8000/health; echo

step "Done. The stack is running: backend at http://localhost:8000/docs"
