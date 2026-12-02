
FROM python:3.12-slim

WORKDIR /app

RUN apt-get update \
 && apt-get upgrade -y \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN sed -i 's/requests==2.19.0/requests==2.32.4/' requirements.txt \
 && pip install --no-cache-dir -r requirements.txt

COPY solutions/app_fixed.py app.py

RUN useradd -u 10001 appuser

USER appuser

EXPOSE 5000

CMD ["python", "app.py"]

