# My RAG Pipeline

A complete RAG pipeline over my course notes. It loads 6 documents from `docs/`, splits them into paragraph chunks, stores them in a persistent ChromaDB collection, retrieves the top 3 chunks for a question, and has a local Ollama model (`llama3.2:1b`) answer using only those chunks.

## Run it

```bash
pip install chromadb requests
ollama pull llama3.2:1b
python my_rag.py           # ask questions until you type quit
python my_rag.py --test    # run the 3 test questions and save test_results.md
```

Set `OLLAMA_URL` to use Ollama running on another computer (default `http://localhost:11434`).

## Pipeline

1. **Ingest** - `load_documents()` splits each file on blank lines and joins headings to the paragraph after them. `ingest()` upserts the chunks into ChromaDB (`./rag_chroma`) with the source file and chunk index as metadata.
2. **Retrieve** - `retrieve()` returns the top 3 chunks with their source and distance. They are printed before the answer.
3. **Generate** - `generate()` sends a system prompt (answer only from context, cite sources, say "I don't have information about that in my notes" when it isn't there) plus the chunks and question to Ollama's `/api/chat`. If Ollama isn't running, the model isn't pulled, or the request times out, it returns a clear error message instead of crashing.

## Test Results

Full output is in [test_results.md](test_results.md).

| Type | Question | Top chunk (distance) | Result |
|---|---|---|---|
| Answerable | How do I keep values between re-runs in Streamlit? | streamlit.md (0.523) | Correct answer about `st.session_state` from the notes |
| Related, not covered | How do I deploy a FastAPI app to the cloud? | fastapi.md (0.531) | Said it doesn't have that in my notes |
| Out of scope | What is the best recipe for chocolate chip cookies? | databases_sql.txt (0.891) | Said it doesn't have that in my notes |

**What I noticed:**
- Retrieval found the right file for the answerable question, and the answer matched my notes.
- For the related question, retrieval returned FastAPI chunks that were close in topic but didn't cover deployment. The model refused instead of making something up, which is what the system prompt asked for.
- The out-of-scope question's best distance was 0.891, much worse than the 0.52-0.53 of the other two. A distance cutoff around 0.8 could skip calling the model at all for questions like that.
- The model didn't add the `[Source: ...]` citation even though the system prompt asked for it. A 1B model doesn't always follow formatting instructions, so a bigger model or showing the sources in the code would make citations reliable.

## Guardrails (`guarded_rag.py`)

`guarded_rag.py` reuses the same documents and collection and adds 4 guardrails:

1. **Distance threshold** - only chunks with distance below 1.0 are sent to the LLM. If none pass, it returns "I don't have relevant information about that in my notes." without calling the LLM.
2. **Confidence levels** - based on the best chunk's distance: high (< 0.5), medium (< 1.0), low (1.0 and up).
3. **Stronger system prompt** - never make up information, say "I don't know" for anything missing, cite sources, ask for clarification on unclear questions.
4. **Structured response** - every answer is a dictionary with `answer`, `sources`, `confidence`, `chunks_retrieved`, and `best_distance`.

```bash
python guarded_rag.py --test
```

### Results

Full structured responses are in [guardrail_results.md](guardrail_results.md).

| Type | Question | Best distance | Confidence | What happened |
|---|---|---|---|---|
| In-scope | How do I keep values between re-runs in Streamlit? | 0.523 | medium | Correct answer about `st.session_state` from streamlit.md |
| Partially in-scope | How do I add JWT login to my FastAPI app and deploy it to AWS? | 0.430 | high | Answered the JWT part, but also wrote AWS Lambda deployment steps and a lot of code that are not in my notes |
| Out-of-scope | What is the best recipe for chocolate chip cookies? | 0.891 | medium | Said "I don't know" and explained the context is about databases and Streamlit |
| Ambiguous | How do I make it faster? | 0.800 | medium | Guessed it meant the embedding model, gave some tips not in my notes, then asked for more details |

### What I learned

- **Confidence measures retrieval, not the answer.** The partially in-scope question got "high" confidence because the JWT chunks matched well, but the model still made up the AWS part. A high score only means good chunks were found.
- **A threshold of 1.0 is too loose for this data.** The cookie question's best chunk was 0.891, so it still passed the filter and only the system prompt stopped a bad answer. My real questions scored 0.43 to 0.52, so a threshold around 0.8 would block off-topic questions before they reach the LLM.
- **The stronger prompt helped but didn't fully work with a 1B model.** It said "I don't know" for the cookie question and asked for clarification on the vague one, but it still added outside knowledge on the AWS question. A bigger model or a stricter check on the answer would help.

## RAG API (`my_rag_api.py`)

The pipeline served with FastAPI, with Pydantic schemas for every request and response and CORS turned on for a frontend.

```bash
pip install -r requirements.txt
uvicorn my_rag_api:app --reload
# open http://localhost:8000/docs
```

| Endpoint | What it does |
|---|---|
| `POST /ask` | Takes `question`, `n_results` (1-10), `max_distance`. Returns `answer`, `sources` (text, file, distance), and `confidence` |
| `POST /ingest` | Loads `docs/` into ChromaDB (upsert, so it is safe to run again) |
| `GET /stats` | Chunk count, source files, LLM model, embedding model |
| `GET /health` | Checks ChromaDB, Ollama, and that the model is pulled. Returns `healthy` or `degraded` |

**Error handling:**
- Ollama not running → `503 Service Unavailable` with a message to start Ollama
- No documents ingested → `/ask` returns "No documents have been ingested yet. Call POST /ingest first."
- Empty or blank question → `422` validation error from the Pydantic validator
- No chunks under `max_distance` → "I don't have relevant information about that in my notes." without calling the LLM

### Swagger UI test results (llama3.2:1b)

| Test | Status | Result |
|---|---|---|
| `GET /health` | 200 | `healthy` - ChromaDB, Ollama, and the model all available |
| `POST /ask` before ingesting | 200 | "No documents have been ingested yet. Call POST /ingest first." |
| `POST /ingest` | 200 | 44 chunks from 6 files |
| `GET /stats` | 200 | 44 chunks, 6 source files, llama3.2:1b |
| `POST /ask` "How do I keep values between re-runs in Streamlit?" | 200 | Correct `st.session_state` answer, top source streamlit.md (0.523), confidence medium |
| `POST /ask` cookie recipe with `max_distance` 0.8 | 200 | "I don't have relevant information about that in my notes." - no sources, LLM not called |
| `POST /ask` with a blank question | 422 | "Question cannot be empty" |

## Docker (`Dockerfile`)

The RAG API runs in a container built from `python:3.11-slim`.

```bash
docker build -t my-rag-api .
docker run -p 8000:8000 my-rag-api
# open http://localhost:8000/docs, call POST /ingest, then POST /ask
```

How the Dockerfile is set up:
- Installs `build-essential` for packages that compile during install
- Copies `requirements.txt` **before** the code and runs `pip install --no-cache-dir`, so the slow install layer stays cached when only the code changes
- Copies `my_rag.py`, `my_rag_api.py`, and `docs/`
- Sets `OLLAMA_URL=http://host.docker.internal:11434` - inside a container `localhost` is the container itself, so this is how it reaches the Ollama app on my Mac
- Exposes port 8000 and runs uvicorn on `0.0.0.0` so it accepts connections from outside the container

`.dockerignore` keeps `__pycache__`, `*.pyc`, `.git`, `.env`, `venv`, the ChromaDB folders, and `.DS_Store` out of the image.

`docker_build_test.sh` builds the image, checks caching, runs the container, and tests it. My full output is in [docker_build_log.txt](docker_build_log.txt).

### Results

| Check | Result |
|---|---|
| First build | 1m 28s (2m 28s the very first time, including `build-essential`) |
| Rebuild after changing only a comment in the code | **0.7s** - `apt-get`, `COPY requirements.txt`, and `pip install` were all `CACHED`; only the two `COPY` steps for the code ran again |
| Image size | 1.29 GB on disk (281 MB compressed) |
| `GET /health` from the container | `healthy` - ChromaDB, Ollama (through host.docker.internal), and the model |
| `POST /ingest` | 44 chunks from 6 files |
| `POST /ask` | Correct `st.session_state` answer with 3 sources from streamlit.md |
| Swagger UI at localhost:8000/docs | `/ingest`, `/stats`, and `/ask` ("What does a JOIN do in SQL?") all returned 200 |

### Problem I hit: unpinned versions

The first container built fine, but `/ingest` returned a 500 error. `docker logs` showed `'tokenizers.Tokenizer' object has no attribute 'enable_truncation'`. Because `requirements.txt` had no versions, the container installed the newest `tokenizers` (1.0.0), which removed a function that ChromaDB 1.5.9 still uses. My Mac had older versions, so it worked there. Pinning `chromadb==1.5.9` and `tokenizers==0.23.3` fixed it. This is why images should be built from pinned versions - otherwise the same Dockerfile can build a different, broken image later.

## Docker Compose (`docker-compose.yml`)

The backend and Ollama run as two connected containers.

```bash
docker compose up --build -d
docker compose exec ollama ollama pull llama3.2:1b   # first time only
# open http://localhost:8000/docs
docker compose down                                  # containers removed, volumes kept
```

| Service | What it is | Port on my Mac |
|---|---|---|
| `backend` | My RAG FastAPI app, built from the Dockerfile | 8000 |
| `ollama` | The official `ollama/ollama` image | 11435 (11434 is already used by the Ollama app on my Mac) |

How it is set up:
- **Environment variables** - the backend gets `OLLAMA_URL=http://ollama:11434`. Inside the Compose network the service name `ollama` works as a hostname, so this replaces the `host.docker.internal` setting from the single container. It also gets `OLLAMA_MODEL` and `CHROMA_PATH=/app/chroma_data`.
- **Named volumes** - `chroma_data` holds the ChromaDB documents and `ollama_models` holds the downloaded model, so both survive `docker compose down`.
- **depends_on** - the backend starts after the Ollama container.
- `/health` now reports `"ollama": "connected"` and the document count, and there is a `GET /` root endpoint.

`compose_test.sh` runs the whole check. My output (with download progress bars removed) is in [compose_log.txt](compose_log.txt).

### Results

| Step | Result |
|---|---|
| `docker compose up --build` | Built the backend, pulled `ollama/ollama`, created both volumes and the network, started both containers |
| Pull `llama3.2:1b` into the Ollama container | 1.3 GB, stored in the `ollama_models` volume |
| `GET /` | `{"message":"RAG API running","model":"llama3.2:1b"}` |
| `GET /health` | `healthy`, `"ollama": "connected"`, `"ollama_url": "http://ollama:11434"` |
| `POST /ingest` | 44 chunks from 6 files |
| `POST /ask` "What does a JOIN do in SQL?" | Correct answer from databases_sql.txt, answered by the Ollama **container** |
| Document count before restart | 44 |
| `docker compose down` | Both containers and the network removed; both volumes still listed |
| `docker compose up` again, no ingest | Started in seconds - no image or model download |
| Document count after restart | **44** - the data survived in the `chroma_data` volume |

The slow part was the first run only: downloading the `ollama/ollama` image and the 1.3 GB model at about 2 MB/s. The container can't see the model my Ollama app already has, so it needs its own copy - but because it is in a volume, it never downloads again.

## Configuration (`config.py` + `.env`)

All settings live in one `Settings` class in `config.py`. Each one is read from an environment variable with a default that works locally:

| Setting | Default (local) | In Docker Compose (`.env`) |
|---|---|---|
| `OLLAMA_URL` | `http://localhost:11434` | `http://ollama:11434` |
| `MODEL_NAME` | `llama3.2:1b` | `llama3.2:1b` |
| `CHROMA_PATH` | `./rag_api_db` | `/app/chroma_data` (the volume) |
| `COLLECTION_NAME` | `documents` | `documents` |
| `DOCS_DIRECTORY` | `docs` | `docs` |
| `MAX_RESULTS` | `3` | `3` - default `n_results` for `/ask` |
| `CONFIDENCE_THRESHOLD` | `1.0` | `1.0` - default `max_distance` for `/ask` |
| `DEBUG` | `false` | `true` - prints the loaded config on startup |

- `.env.example` documents every setting (no secrets). Copy it to `.env` to run: `cp .env.example .env`
- `.env` is in both `.gitignore` and `.dockerignore`, so it never goes to GitHub or into the image
- `docker-compose.yml` loads it with `env_file: .env`

`env_test.sh` checks all of it. My output is in [env_log.txt](env_log.txt):

| Check | Result |
|---|---|
| `.env` ignored | `git check-ignore` matched `.gitignore:1:.env`, and `.dockerignore` lists `.env` |
| Config loaded in the container | `DEBUG=true` printed all 8 settings from `.env` in `docker compose logs backend` |
| Before the change | `/` reported `llama3.2:1b`, `/health` healthy with 44 documents |
| Changed `MODEL_NAME=llama3.2:3b` in `.env`, restarted **without rebuilding** | `/` reported `llama3.2:3b`. `/health` showed `model_available: false` because that model isn't pulled - which shows the app really used the new name |
| Changed it back and restarted | `healthy` again, and `/ask` answered correctly |

Changing a setting only needs a restart, not a new image - the same image works for any environment.
