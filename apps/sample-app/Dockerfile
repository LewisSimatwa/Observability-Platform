FROM python:3.12-slim
WORKDIR /app
RUN pip install flask prometheus-client --no-cache-dir
COPY app.py .
EXPOSE 8080
CMD ["python", "app.py"]