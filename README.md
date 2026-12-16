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
