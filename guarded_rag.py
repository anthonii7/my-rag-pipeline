"""My RAG pipeline with guardrails added.

Builds on my_rag.py (same documents, chunks, and ChromaDB collection) and adds:
  1. Distance threshold filtering - weak chunks never reach the LLM
  2. Confidence levels - high / medium / low based on the best distance
  3. A stronger system prompt - no made-up information, say "I don't know", cite sources
  4. Structured responses - a dictionary with answer, sources, confidence, chunks_retrieved

    python guarded_rag.py            ask questions until you type quit
    python guarded_rag.py --test     run the 4 test queries and save guardrail_results.md
"""

import json
import sys

import requests

from my_rag import MODEL, OLLAMA_URL, get_collection, ingest, retrieve

DISTANCE_THRESHOLD = 1.0   # chunks at or above this distance are dropped
HIGH_CONFIDENCE = 0.5      # best distance below this = high
MEDIUM_CONFIDENCE = 1.0    # best distance below this = medium, otherwise low
N_RESULTS = 3

NO_INFO_ANSWER = "I don't have relevant information about that in my notes."

GUARDED_SYSTEM_PROMPT = (
    "You are a study assistant for a student learning Python and AI engineering.\n"
    "Rules:\n"
    "1. Answer ONLY using the context provided. Never make up information.\n"
    "2. If the context does not fully answer the question, say \"I don't know\" for the "
    "part that is missing. Do not fill the gap with outside knowledge.\n"
    "3. Cite the source file after every fact, like [Source: fastapi.md].\n"
    "4. If the question is unclear, say what you can answer from the context and ask the "
    "user to be more specific.\n"
    "5. Keep the answer under 150 words."
)

TEST_QUERIES = [
    ("In-scope", "How do I keep values between re-runs in Streamlit?"),
    ("Partially in-scope", "How do I add JWT login to my FastAPI app and deploy it to AWS?"),
    ("Out-of-scope", "What is the best recipe for chocolate chip cookies?"),
    ("Ambiguous", "How do I make it faster?"),
]


def confidence_level(best_distance):
    """Guardrail 2: turns the best chunk's distance into a confidence label."""
    if best_distance < HIGH_CONFIDENCE:
        return "high"
    if best_distance < MEDIUM_CONFIDENCE:
        return "medium"
    return "low"


def filter_chunks(chunks, threshold=DISTANCE_THRESHOLD):
    """Guardrail 1: keeps only chunks closer than the threshold."""
    return [c for c in chunks if c["distance"] < threshold]


def call_ollama(question, chunks):
    """Guardrail 3: sends the question and filtered context with the strict system prompt."""
    context = "\n\n".join(f"[Source: {c['source']}]\n{c['text']}" for c in chunks)
    payload = {
        "model": MODEL,
        "messages": [
            {"role": "system", "content": GUARDED_SYSTEM_PROMPT},
            {"role": "user", "content": f"CONTEXT:\n{context}\n\nQUESTION: {question}"},
        ],
        "stream": False,
        "options": {"temperature": 0.1},
    }
    try:
        response = requests.post(f"{OLLAMA_URL}/api/chat", json=payload, timeout=120)
    except requests.exceptions.ConnectionError:
        return "[Error] Can't reach Ollama. Start the Ollama app or run: ollama serve"
    except requests.exceptions.Timeout:
        return "[Error] Ollama took too long to respond. Try again."
    if not response.ok:
        return f"[Error] Ollama returned status {response.status_code}"
    return response.json()["message"]["content"].strip()


def guarded_ask(collection, question, threshold=DISTANCE_THRESHOLD):
    """Runs the pipeline with all 4 guardrails.

    Guardrail 4: always returns the same structure:
        {"answer", "sources", "confidence", "chunks_retrieved", "best_distance"}
    """
    question = question.strip()
    if not question:
        return {"answer": "Please type a question.", "sources": [], "confidence": "low",
                "chunks_retrieved": 0, "best_distance": None}

    chunks = retrieve(collection, question, n_results=N_RESULTS)
    best_distance = min(c["distance"] for c in chunks) if chunks else None
    confidence = confidence_level(best_distance) if chunks else "low"

    relevant = filter_chunks(chunks, threshold)
    if not relevant:
        # Nothing is close enough, so the LLM is never called and can't make something up
        return {"answer": NO_INFO_ANSWER, "sources": [], "confidence": confidence,
                "chunks_retrieved": 0, "best_distance": round(best_distance, 3) if chunks else None}

    answer = call_ollama(question, relevant)
    sources = sorted({c["source"] for c in relevant})
    return {
        "answer": answer,
        "sources": sources,
        "confidence": confidence,
        "chunks_retrieved": len(relevant),
        "best_distance": round(best_distance, 3),
    }


def print_response(label, question, result):
    """Prints one structured response."""
    print("=" * 60)
    print(f"{label}: {question}")
    print("=" * 60)
    print(json.dumps(result, indent=2))
    print()


def run_tests(collection):
    """Runs the 4 query types and saves the structured responses."""
    lines = ["# Guardrail Test Results", "",
             f"Model: {MODEL} | Distance threshold: {DISTANCE_THRESHOLD} | "
             f"High < {HIGH_CONFIDENCE}, Medium < {MEDIUM_CONFIDENCE}, Low otherwise", ""]
    for label, question in TEST_QUERIES:
        result = guarded_ask(collection, question)
        print_response(label, question, result)
        lines += [f"## {label}", f"**Question:** {question}", "",
                  "```json", json.dumps(result, indent=2), "```", ""]

    with open("guardrail_results.md", "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("Saved guardrail_results.md")


if __name__ == "__main__":
    collection = get_collection()
    count = ingest(collection)
    print(f"Indexed {count} chunks. Distance threshold: {DISTANCE_THRESHOLD}\n")

    if "--test" in sys.argv:
        run_tests(collection)
    else:
        print("Ask a question about my notes (type 'quit' to stop).")
        while True:
            question = input("\nYou: ").strip()
            if question.lower() == "quit":
                print("Goodbye!")
                break
            print_response("Response", question, guarded_ask(collection, question))
