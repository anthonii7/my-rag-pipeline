# Test Results

Model: llama3.2:1b

## Answerable
**Question:** How do I keep values between re-runs in Streamlit?

**Retrieved chunks:**
- streamlit.md (chunk 0, distance 0.523)
- streamlit.md (chunk 6, distance 0.676)
- streamlit.md (chunk 2, distance 0.697)

**Answer:**

You can keep values between re-runs in Streamlit using `st.session_state`. You initialize a value once with `if "count" not in st.session_state:` and then read and change it like a dictionary.

## Related, not directly covered
**Question:** How do I deploy a FastAPI app to the cloud?

**Retrieved chunks:**
- fastapi.md (chunk 0, distance 0.531)
- fastapi.md (chunk 1, distance 0.623)
- streamlit.md (chunk 6, distance 0.635)

**Answer:**

I don't have information about that in my notes.

## Out of scope
**Question:** What is the best recipe for chocolate chip cookies?

**Retrieved chunks:**
- databases_sql.txt (chunk 7, distance 0.891)
- streamlit.md (chunk 2, distance 0.900)
- databases_sql.txt (chunk 6, distance 0.933)

**Answer:**

I don't have information about that in my notes.

