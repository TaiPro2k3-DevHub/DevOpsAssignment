FROM python:3.12-slim

# Cài đặt uv & uvx từ official image của Astral
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

# Cài đặt Terraform từ official image của HashiCorp
COPY --from=hashicorp/terraform:latest /bin/terraform /usr/local/bin/terraform

# Thiết lập biến môi trường
ENV PYTHONUNBUFFERED=1 \
    UV_LINK_MODE=copy

WORKDIR /workspace

CMD ["/bin/bash"]