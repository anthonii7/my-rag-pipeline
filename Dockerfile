# Use the official Python slim image
FROM python:3.11-slim

# Set the working directory inside the container
WORKDIR /app

# Install system dependencies needed to build some Python packages
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements first so this layer stays cached when only the code changes
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy the application code and documents
COPY config.py my_rag.py my_rag_api.py ./
COPY docs/ ./docs/

# Inside a container, "localhost" is the container itself.
# host.docker.internal reaches the Ollama app running on my Mac.
ENV OLLAMA_URL=http://host.docker.internal:11434

EXPOSE 8000

# 0.0.0.0 so the API accepts connections from outside the container
CMD ["uvicorn", "my_rag_api:app", "--host", "0.0.0.0", "--port", "8000"]
