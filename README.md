# Smart AI Support Ticket Portal

An enterprise IT support ticket portal built with **.NET 10 Blazor Web App (Interactive Server)** and **local Ollama** AI inference. Ticket submission always works even when Ollama is offline.

## Prerequisites

- .NET 10 SDK
- Visual Studio Code with C# Dev Kit
- Ollama (installed locally or via Docker Compose)

## Ollama Setup

Start Ollama via Docker Compose:

    docker compose up -d

Pull the required chat and embedding models:

    ollama pull qwen2.5:1.5b
    ollama pull nomic-embed-text

If running Ollama inside Docker Compose:

    docker compose exec ollama ollama pull qwen2.5:1.5b
    docker compose exec ollama ollama pull nomic-embed-text

Verify installed models:

    ollama list

### Test Ollama Health

    curl http://localhost:11434/api/tags

## Run the Application

    dotnet restore
    dotnet build
    dotnet run --project src/SmartSupport.Web

By default, the application starts at:
- http://localhost:5088
- https://localhost:7088