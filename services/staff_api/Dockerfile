#This file is another multi-stage build.
#Stage 1 installs the dependencies into an isolated prefix
FROM python:3.14-slim AS builder
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

#Stage 2 creates the small runtime image
FROM python:3.14-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
RUN groupadd --system --gid 10001 app \
 && useradd --system --uid 10001 --gid app --no-create-home app
WORKDIR /app
COPY --from=builder /install /usr/local
COPY --chown=10001:10001 . .
USER 10001:10001
EXPOSE 5000
CMD ["uvicorn","app:app","--host","0.0.0.0","--port","5000"]