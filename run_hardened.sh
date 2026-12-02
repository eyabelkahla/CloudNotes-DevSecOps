#!/bin/bash

sudo docker rm -f app 2>/dev/null || true

sudo docker run -d --name app --network devsecops -p 5050:5000 \
  --read-only --tmpfs /tmp --cap-drop ALL \
  --security-opt no-new-privileges \
  --memory 128m --pids-limit 100 \
  cloudnotes:secure
