FROM alpine:3.21

ARG PB_VERSION=0.40.6

RUN apk add --no-cache \
    unzip \
    ca-certificates \
    curl

# Download and extract PocketBase binary for linux/amd64.
ADD https://github.com/pocketbase/pocketbase/releases/download/v${PB_VERSION}/pocketbase_${PB_VERSION}_linux_amd64.zip /tmp/pb.zip
RUN unzip /tmp/pb.zip -d /pb/ && rm /tmp/pb.zip

# Copy server-side hooks and migrations (NEVER copy .env or local pb_data/).
COPY pb_hooks /pb/pb_hooks
COPY pb_migrations /pb/pb_migrations

# Mount a persistent volume at /pb/pb_data on your hosting provider.
VOLUME ["/pb/pb_data"]

EXPOSE 8080

# Set GEMINI_API_KEY as a secret environment variable on your host.
CMD ["/pb/pocketbase", "serve", "--http=0.0.0.0:8080", "--dir=/pb/pb_data"]
