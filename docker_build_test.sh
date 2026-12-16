#!/bin/bash
# Builds the RAG API image, checks layer caching, runs the container, and tests it.
#   bash docker_build_test.sh 2>&1 | tee docker_build_log.txt

step() { echo; echo "========== $1 =========="; }

if ! docker info > /dev/null 2>&1; then
    echo "Docker is not running. Open Docker Desktop and wait for 'Engine running'."
    exit 1
fi

# free port 8000 (the hello API from the last exercise) and remove an old run of this one
docker rm -f api1 rag-api > /dev/null 2>&1

step "1. First build"
time docker build --progress=plain -t my-rag-api .

step "2. Change only a comment in the code, then rebuild"
echo "# cache test" >> my_rag_api.py
time docker build --progress=plain -t my-rag-api . 2>&1 | grep -E "^#[0-9]+ \[|CACHED|DONE"
git checkout -- my_rag_api.py   # put the file back the way it was

step "3. Image size"
docker images my-rag-api

step "4. Run the container"
docker run -d -p 8000:8000 --name rag-api my-rag-api
echo "Waiting for the API to start..."
for i in $(seq 1 30); do
    curl -s http://localhost:8000/health > /dev/null && break
    sleep 2
done

step "5. GET /health"
curl -s http://localhost:8000/health; echo

step "6. POST /ingest (the first time downloads the embedding model inside the container)"
curl -s -X POST http://localhost:8000/ingest; echo

step "7. POST /ask"
curl -s -X POST http://localhost:8000/ask -H "Content-Type: application/json" \
  -d '{"question": "How do I keep values between re-runs in Streamlit?"}'; echo

step "8. docker ps"
docker ps

step "Done. The API is running in Docker at http://localhost:8000/docs"
