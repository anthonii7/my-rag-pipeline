# Guardrail Test Results

Model: llama3.2:1b | Distance threshold: 1.0 | High < 0.5, Medium < 1.0, Low otherwise

## In-scope
**Question:** How do I keep values between re-runs in Streamlit?

```json
{
  "answer": "You can use `st.session_state` to keep values between re-runs in Streamlit. You initialize a value once with `if \"count\" not in st.session_state:` and then read and change it like a dictionary.\n\nExample:\n```python\nimport streamlit as st\n\n# Initialize a value\nst.session_state.count = 0\n\n# Read the value\nif \"count\" not in st.session_state:\n    st.session_state.count = 0\n\n# Change the value\nst.session_state.count += 1\n\n# Display the value\nprint(st.session_state.count)\n```\nThis will keep the value of `count` between re-runs.",
  "sources": [
    "streamlit.md"
  ],
  "confidence": "medium",
  "chunks_retrieved": 3,
  "best_distance": 0.523
}
```

## Partially in-scope
**Question:** How do I add JWT login to my FastAPI app and deploy it to AWS?

```json
{
  "answer": "You can add JWT login to your FastAPI app by using the `FastAPI` library and the `jwt` library for token verification and signing. Here's an example of how you can do it:\n\n```python\nfrom fastapi import FastAPI, Depends, HTTPException\nfrom fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm\nfrom pydantic import BaseModel\nfrom datetime import datetime, timedelta\nfrom typing import Optional\nimport jwt\nimport secrets\nimport time\n\napp = FastAPI()\n\n# Generate a secret key for signing and verifying JWTs\nsecret_key = secrets.token_urlsafe(32)\n\n# In-memory storage for user data\nusers = {}\n\n# Define a Pydantic model for user data\nclass User(BaseModel):\n    id: int\n    username: str\n\n# Define a function to verify JWTs\ndef verify_token(token: str):\n    try:\n        payload = jwt.decode(token, secret_key, algorithms=['HS256'])\n        return payload\n    except jwt.ExpiredSignatureError:\n        return {\"error\": \"Token has expired\"}\n    except jwt.InvalidTokenError:\n        return {\"error\": \"Invalid token\"}\n\n# Define a function to login\ndef login_user(form_data: OAuth2PasswordRequestForm = Depends()):\n    username = form_data.username\n    password = form_data.password\n\n    # Check if the username and password are valid\n    if not username or not password:\n        return {\"error\": \"Invalid username or password\"}\n\n    # Hash the password\n    hashed_password = secrets.hash(password)\n\n    # Check if the username exists\n    if username not in users:\n        return {\"error\": \"Invalid username or password\"}\n\n    # Verify the password\n    if hashed_password != users[username]:\n        return {\"error\": \"Invalid username or password\"}\n\n    # Create a JWT\n    token = jwt.encode({\n        \"exp\": time.time() + 60,  # 1 minute expiration\n        \"sub\": username\n    }, secret_key, algorithm=\"HS256\")\n\n    # Save the token in session state\n    users[username] = token\n    return {\"token\": token.decode(\"utf-8\")}\n\n# Define a route for login\n@app.post(\"/login\", response_model=User)\ndef login(form_data: OAuth2PasswordRequestForm = Depends()):\n    token = login_user(form_data)\n    return {\"token\": token}\n```\n\nTo deploy this app to AWS, you'll need to create an AWS API Gateway REST API and a Lambda function that will handle the authentication flow. Here's an example of how you can do it:\n\n```python\nfrom fastapi import FastAPI\nfrom fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm\nfrom pydantic import BaseModel\nfrom datetime import datetime, timedelta\nfrom typing import Optional\nimport jwt\nimport secrets\nimport time\n\napp = FastAPI()\n\n# Generate a secret key for signing and verifying JWTs\nsecret_key = secrets.token_urlsafe(32)\n\n# In-memory storage for user data\nusers = {}\n\n# Define a Pydantic model for user data\nclass User(BaseModel):\n    id: int\n    username: str\n\n# Define a function to verify JWTs\ndef verify_token(token: str):\n    try:\n        payload = jwt.decode(token, secret_key, algorithms=['HS256'])\n        return payload\n    except jwt.ExpiredSignatureError:\n        return {\"error\": \"Token has expired\"}\n    except jwt.InvalidTokenError:\n        return {\"error\": \"Invalid token\"}\n\n# Define a function to login\ndef login_user(form_data: OAuth2PasswordRequestForm = Depends()):\n    username = form_data.username\n    password = form_data.password\n\n    # Check if the username and password are valid\n    if not username or not password:\n        return {\"error\": \"Invalid username or password\"}\n\n    # Hash the password\n    hashed_password = secrets.hash(password)\n\n    # Check if the username exists\n    if username not in users:\n        return {\"error\": \"Invalid username or password\"}\n\n    # Verify the password\n    if hashed_password != users[username]:\n        return {\"error\": \"Invalid username or password\"}\n\n    # Create a JWT\n    token = jwt.encode({\n        \"exp\": time.time() + 60,  # 1 minute expiration\n        \"sub\": username\n    }, secret_key, algorithm=\"HS256\")\n\n    # Save the token in session state\n    users[username] = token\n    return {\"token\": token.decode(\"utf-8\")}\n\n# Define a route for login\n@app.post(\"/login\", response_model=User)\ndef login(form_data: OAuth2PasswordRequestForm = Depends()):\n    token = login_user(form_data)\n    return {\"token\": token}\n```\n\nTo deploy this app to AWS, you'll need to create an API Gateway REST API and a Lambda function that will handle the authentication flow. You can use the AWS CLI to deploy the Lambda function:\n\n```bash\naws lambda deploy --function-name login --zip-file file://path/to/login.py\n```\n\nThis will deploy the Lambda function to AWS. You can then use the AWS API Gateway REST API to test the authentication flow.",
  "sources": [
    "fastapi.md",
    "streamlit.md"
  ],
  "confidence": "high",
  "chunks_retrieved": 3,
  "best_distance": 0.43
}
```

## Out-of-scope
**Question:** What is the best recipe for chocolate chip cookies?

```json
{
  "answer": "I don't know. The question is about a recipe, but the context only talks about using SQLAlchemy for database operations and Streamlit for creating a simple web application. There is no mention of cooking or recipes.",
  "sources": [
    "databases_sql.txt",
    "streamlit.md"
  ],
  "confidence": "medium",
  "chunks_retrieved": 3,
  "best_distance": 0.891
}
```

## Ambiguous
**Question:** How do I make it faster?

```json
{
  "answer": "You can optimize the performance of the sentence-transformers model by:\n\n*   Using the `cache` parameter when loading the model, which can significantly reduce the time it takes to load the model.\n*   Using the `cache_dir` parameter to specify the directory where the model should be cached, which can help reduce the time it takes to load the model.\n*   Using the `max_length` parameter to limit the length of the input text, which can help reduce the amount of data that needs to be processed.\n*   Using the `num_finetuning_steps` parameter to limit the number of fine-tuning steps, which can help reduce the amount of computational resources required.\n\nYou can also try to use the `sentence-transformers.all-MiniLM-L6-v2` model, which is a pre-trained model that is optimized for performance. However, this model may not be suitable for all use cases, and you may need to fine-tune it on your specific dataset.\n\nI don't know how to optimize the performance of the sentence-transformers model for your specific use case. Can you provide more information about your use case and what you are trying to achieve?",
  "sources": [
    "embeddings.md",
    "fastapi.md",
    "rest_apis.md"
  ],
  "confidence": "medium",
  "chunks_retrieved": 3,
  "best_distance": 0.8
}
```

