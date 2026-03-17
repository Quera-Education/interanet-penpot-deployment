#!/bin/bash

echo "Pulling latest Penpot images..."
docker compose pull

echo "Recreating containers..."
docker compose up -d

echo "Removing old unused images..."
docker image prune -f

echo "Penpot update complete!"
