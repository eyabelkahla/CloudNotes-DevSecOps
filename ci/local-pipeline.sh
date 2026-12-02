#!/bin/bash

NETWORK="devsecops"
APP_IMAGE="cloudnotes:ci"
APP_CONTAINER="app_ci"

secrets() {
    echo "=== SECRETS : GITLEAKS ==="
    sudo docker run --rm \
      -v "$PWD":/p \
      zricethezav/gitleaks detect -s /p
}

sast() {
    echo "=== SAST : SEMGREP ==="
    sudo docker run --rm \
      -v "$PWD":/src \
      semgrep/semgrep \
      semgrep --error --config p/python /src
}

iac() {
    echo "=== IaC : CHECKOV ==="

    echo "--- Analyse Terraform ---"
    sudo docker run --rm \
      -v "$PWD":/tf \
      bridgecrew/checkov \
      -d /tf/tf \
      --check CKV_AWS_20 || return $?

    echo "--- Analyse Kubernetes ---"
    sudo docker run --rm \
      -v "$PWD":/tf \
      bridgecrew/checkov \
      -d /tf/k8s \
      --check CKV_K8S_16,CKV_K8S_13,CKV_K8S_14,CKV_K8S_43
}

build() {
    echo "=== BUILD ==="
    sudo docker build -t "$APP_IMAGE" . || return $?

    echo "=== SCA : TRIVY ==="
    sudo docker run --rm \
      -v /var/run/docker.sock:/var/run/docker.sock \
      aquasec/trivy \
      image --ignore-unfixed --exit-code 1 \
      --severity HIGH,CRITICAL "$APP_IMAGE"
}

dast() {
    echo "=== DAST : OWASP ZAP ==="

    sudo docker rm -f "$APP_CONTAINER" 2>/dev/null || true

    sudo docker network inspect "$NETWORK" >/dev/null 2>&1 || \
      sudo docker network create "$NETWORK" || return $?

    sudo docker run -d \
      --name "$APP_CONTAINER" \
      --network "$NETWORK" \
      "$APP_IMAGE" || return $?

    echo "Attente du démarrage de l'application..."
    sleep 5

    local status=0

    sudo docker run --rm \
      --network "$NETWORK" \
      -v "$PWD":/zap/wrk:rw \
      ghcr.io/zaproxy/zaproxy:stable \
      zap-baseline.py \
      -t "http://${APP_CONTAINER}:5000" \
      -r zap_ci.html \
      -I || status=$?

    sudo docker rm -f "$APP_CONTAINER" >/dev/null 2>&1 || true

    if [ "$status" -eq 0 ]; then
        echo "Rapport ZAP : zap_ci.html"
    fi

    return "$status"
}

run_step() {
    local name="$1"
    shift

    echo ""
    echo "========== $name =========="

    if "$@"; then
        echo "[VERT] $name"
        return 0
    else
        local status=$?
        echo "[ROUGE] $name"
        return "$status"
    fi
}

case "$1" in
    all)
        run_step "SECRETS" secrets &&
        run_step "SAST" sast &&
        run_step "IaC" iac &&
        run_step "BUILD + TRIVY" build &&
        run_step "DAST" dast
        ;;

    build)
        run_step "BUILD + TRIVY" build
        ;;

    dast)
        run_step "DAST" dast
        ;;

    iac)
        run_step "IaC" iac
        ;;

    *)
        echo "Usage :"
        echo "  bash ci/local-pipeline.sh all"
        echo "  bash ci/local-pipeline.sh build"
        echo "  bash ci/local-pipeline.sh dast"
        echo "  bash ci/local-pipeline.sh iac"
        exit 1
        ;;
esac
