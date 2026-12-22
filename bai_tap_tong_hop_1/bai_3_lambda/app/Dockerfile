FROM public.ecr.aws/lambda/python:3.12

COPY requirements.txt ${LAMBDA_TASK_ROOT}/
RUN pip install --no-cache-dir -r ${LAMBDA_TASK_ROOT}/requirements.txt

COPY models.py services.py main.py ${LAMBDA_TASK_ROOT}/

# Optional: pass --build-arg PADDING_MB=250 to simulate a ~400MB deployment package
ARG PADDING_MB=0
RUN if [ "$PADDING_MB" -gt "0" ]; then \
      dd if=/dev/zero of=${LAMBDA_TASK_ROOT}/package_padding.bin bs=1M count=${PADDING_MB}; \
    fi

CMD ["main.handler"]
