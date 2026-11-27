pipeline {
  agent any

  options {
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '50'))
  }

  parameters {
    string(
      name: 'RELEASE_TAG',
      defaultValue: '',
      description: 'Optional release tag (e.g. v1.0.0) to trigger PROD promotion manually'
    )
    booleanParam(
      name: 'ROLLBACK_PROD',
      defaultValue: false,
      description: 'Check to roll back PROD (opsflow-prod) to the previous Kubernetes revision'
    )
  }

  triggers {
    pollSCM('H/2 * * * *')
  }

  stages {
    stage('1. Checkout') {
      steps {
        echo '=================================================='
        echo 'STEP 1: Checking out source from GitHub'
        echo '=================================================='
        checkout scm
      }
    }

    stage('2. Backend Tests') {
      when {
        expression { return !params.ROLLBACK_PROD }
      }
      steps {
        echo '=================================================='
        echo 'STEP 2: Running backend automated tests'
        echo '=================================================='
        sh '''
          docker run --rm -v "${WORKSPACE}/backend:/src:ro" node:20-alpine \
            sh -c "cp -r /src /tmp/app && cd /tmp/app && npm ci && npm test"
        '''
      }
    }

    stage('3. Build Both Images') {
      when {
        expression { return !params.ROLLBACK_PROD }
      }
      steps {
        echo '=================================================='
        echo 'STEP 3: Building backend and frontend Docker images'
        echo '=================================================='
        sh 'NO_IMPORT=1 bash scripts/build-images.sh'
      }
    }

    stage('4. Trivy Security Scan') {
      when {
        expression { return !params.ROLLBACK_PROD }
      }
      steps {
        echo '=================================================='
        echo 'STEP 4: Scanning both images (gate: HIGH,CRITICAL)'
        echo '=================================================='
        sh '''
          mkdir -p reports
          GIT_SHA=$(git rev-parse --short=7 HEAD)

          for img in "opsflow-vega-backend:${GIT_SHA}" "opsflow-vega-frontend:${GIT_SHA}"; do
            name=$(echo "$img" | cut -d: -f1)
            echo "--- Scanning ${img} ---"
            docker run --rm \
              -v /var/run/docker.sock:/var/run/docker.sock \
              -v /var/lib/jenkins/trivy-cache:/root/.cache/ \
              aquasec/trivy:latest image \
              --no-progress \
              --severity HIGH,CRITICAL \
              -o /dev/stdout "$img" | tee "reports/${name}-trivy.txt"
          done

          echo "--- Enforcing severity gate (HIGH,CRITICAL) ---"
          for img in "opsflow-vega-backend:${GIT_SHA}" "opsflow-vega-frontend:${GIT_SHA}"; do
            docker run --rm \
              -v /var/run/docker.sock:/var/run/docker.sock \
              -v /var/lib/jenkins/trivy-cache:/root/.cache/ \
              aquasec/trivy:latest image \
              --no-progress \
              --severity HIGH,CRITICAL \
              --exit-code 1 \
              "$img"
          done
        '''
      }
    }

    stage('5. Deploy to DEV') {
      when {
        expression { return !params.ROLLBACK_PROD }
      }
      steps {
        echo '=================================================='
        echo 'STEP 5: Importing exact built images & deploying to DEV'
        echo '=================================================='
        sh '''
          GIT_SHA=$(git rev-parse --short=7 HEAD)
          BACKEND_IMG="opsflow-vega-backend:${GIT_SHA}"
          FRONTEND_IMG="opsflow-vega-frontend:${GIT_SHA}"

          docker save "${BACKEND_IMG}" "${FRONTEND_IMG}" | sudo /usr/local/bin/k3s ctr -n k8s.io images import -

          sudo /usr/local/bin/k3s kubectl -n opsflow-dev set image deployment/opsflow-backend backend="${BACKEND_IMG}"
          sudo /usr/local/bin/k3s kubectl -n opsflow-dev set image deployment/opsflow-frontend frontend="${FRONTEND_IMG}"

          sudo /usr/local/bin/k3s kubectl -n opsflow-dev rollout status deployment/opsflow-backend --timeout=120s
          sudo /usr/local/bin/k3s kubectl -n opsflow-dev rollout status deployment/opsflow-frontend --timeout=120s
        '''
      }
    }

    stage('6. Verify DEV') {
      when {
        expression { return !params.ROLLBACK_PROD }
      }
      steps {
        echo '=================================================='
        echo 'STEP 6: Verifying readiness, health, and smoke test'
        echo '=================================================='
        sh '''
          sudo /usr/local/bin/k3s kubectl -n opsflow-dev get pods -o wide

          BACKEND_IP=$(sudo /usr/local/bin/k3s kubectl -n opsflow-dev get svc opsflow-backend -o jsonpath='{.spec.clusterIP}')
          FRONTEND_IP=$(sudo /usr/local/bin/k3s kubectl -n opsflow-dev get svc opsflow-frontend -o jsonpath='{.spec.clusterIP}')

          curl -fsS "http://${BACKEND_IP}:8080/health/live" | grep -q '"alive"'
          curl -fsS "http://${BACKEND_IP}:8080/health/ready" | grep -q '"connected"'
          curl -fsS "http://${BACKEND_IP}:8080/api/version"
          echo ""
          curl -fsS "http://${FRONTEND_IP}/healthz" | grep -q 'ok'
          curl -fsS "http://${FRONTEND_IP}/api/products?limit=2" | grep -q '"products"'
          echo "Smoke test passed: frontend -> backend -> MySQL verified."
        '''
      }
    }

    stage('7. Push to Amazon ECR') {
      when {
        expression { return !params.ROLLBACK_PROD }
      }
      environment {
        AWS_REGION            = 'us-east-2'
        AWS_ACCESS_KEY_ID     = credentials('aws-ecr-access-key-id')
        AWS_SECRET_ACCESS_KEY = credentials('aws-ecr-secret-access-key')
      }
      steps {
        echo '=================================================='
        echo 'STEP 7: Publishing verified images to Amazon ECR'
        echo '=================================================='
        sh '''
          GIT_SHA=$(git rev-parse --short=7 HEAD)

          ACCOUNT_ID=$(docker run --rm \
            -e AWS_ACCESS_KEY_ID \
            -e AWS_SECRET_ACCESS_KEY \
            -e AWS_DEFAULT_REGION="${AWS_REGION}" \
            amazon/aws-cli sts get-caller-identity --query Account --output text | tr -d '\r')

          ECR_REGISTRY="${ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

          docker run --rm \
            -e AWS_ACCESS_KEY_ID \
            -e AWS_SECRET_ACCESS_KEY \
            -e AWS_DEFAULT_REGION="${AWS_REGION}" \
            amazon/aws-cli ecr get-login-password --region "${AWS_REGION}" | \
            docker login --username AWS --password-stdin "${ECR_REGISTRY}"

          for component in backend frontend; do
            local_img="opsflow-vega-${component}:${GIT_SHA}"
            remote_img="${ECR_REGISTRY}/opsflow-vega-${component}:${GIT_SHA}"
            docker tag "${local_img}" "${remote_img}"
            PUSH_OUT=$(docker push "${remote_img}" 2>&1) && echo "$PUSH_OUT" || {
              if echo "$PUSH_OUT" | grep -q "cannot be overwritten because the tag is immutable"; then
                echo "$PUSH_OUT"
                echo "${remote_img} already exists in ECR (immutable) — reusing verified image."
              else
                echo "$PUSH_OUT"
                exit 1
              fi
            }
          done
        '''
      }
    }

    stage('8. Approve PROD Release') {
      when {
        allOf {
          expression { return !params.ROLLBACK_PROD }
          anyOf {
            expression { return params.RELEASE_TAG ==~ /v1\.0\..*/ }
            expression { return sh(script: "git tag --points-at HEAD | grep -qE '^v1\\.0\\.'", returnStatus: true) == 0 }
          }
        }
      }
      steps {
        echo '=================================================='
        echo 'STEP 8: Manual Approval Gate for PROD Promotion'
        echo '=================================================='
        script {
          def detectedTag = params.RELEASE_TAG?.trim()
          if (!detectedTag) {
            detectedTag = sh(script: "git tag --points-at HEAD | grep -E '^v1\\.0\\.' | head -n 1", returnStdout: true).trim()
          }
          env.PROMOTE_TAG = detectedTag
        }
        input message: "Promote release ${env.PROMOTE_TAG} to PROD (3.19.44.99)?", ok: 'Deploy to PROD'
      }
    }

    stage('9. Promote to PROD') {
      when {
        allOf {
          expression { return !params.ROLLBACK_PROD }
          anyOf {
            expression { return params.RELEASE_TAG ==~ /v1\.0\..*/ }
            expression { return sh(script: "git tag --points-at HEAD | grep -qE '^v1\\.0\\.'", returnStatus: true) == 0 }
          }
        }
      }
      environment {
        AWS_REGION            = 'us-east-2'
        AWS_ACCESS_KEY_ID     = credentials('aws-ecr-access-key-id')
        AWS_SECRET_ACCESS_KEY = credentials('aws-ecr-secret-access-key')
      }
      steps {
        echo '=================================================='
        echo 'STEP 9: Promoting same verified image digest to PROD'
        echo '=================================================='
        withCredentials([file(credentialsId: 'k3s-prod-kubeconfig', variable: 'PROD_KUBECONFIG')]) {
          script {
            try {
              sh '''
                GIT_SHA=$(git rev-parse --short=7 HEAD)

                ACCOUNT_ID=$(docker run --rm \
                  -e AWS_ACCESS_KEY_ID \
                  -e AWS_SECRET_ACCESS_KEY \
                  -e AWS_DEFAULT_REGION="${AWS_REGION}" \
                  amazon/aws-cli sts get-caller-identity --query Account --output text | tr -d '\r')

                ECR_REGISTRY="${ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
                BACKEND_ECR="${ECR_REGISTRY}/opsflow-vega-backend:${GIT_SHA}"
                FRONTEND_ECR="${ECR_REGISTRY}/opsflow-vega-frontend:${GIT_SHA}"

                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod set image deployment/opsflow-backend backend="${BACKEND_ECR}"
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod set image deployment/opsflow-frontend frontend="${FRONTEND_ECR}"

                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout status deployment/opsflow-backend --timeout=180s
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout status deployment/opsflow-frontend --timeout=180s
              '''
            } catch (err) {
              echo 'PROD rollout failed! Triggering automatic kubectl rollout undo...'
              sh '''
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout undo deployment/opsflow-backend || true
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout undo deployment/opsflow-frontend || true
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout status deployment/opsflow-backend --timeout=120s || true
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout status deployment/opsflow-frontend --timeout=120s || true
              '''
              throw err
            }
          }
        }
      }
    }

    stage('10. Verify PROD & Compare Digests') {
      when {
        allOf {
          expression { return !params.ROLLBACK_PROD }
          anyOf {
            expression { return params.RELEASE_TAG ==~ /v1\.0\..*/ }
            expression { return sh(script: "git tag --points-at HEAD | grep -qE '^v1\\.0\\.'", returnStatus: true) == 0 }
          }
        }
      }
      steps {
        echo '=================================================='
        echo 'STEP 10: Verifying PROD health & DEV/PROD digests'
        echo '=================================================='
        withCredentials([file(credentialsId: 'k3s-prod-kubeconfig', variable: 'PROD_KUBECONFIG')]) {
          script {
            try {
              sh '''
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod get pods,deploy -o wide

                curl -fsS "http://3.19.44.99/healthz" | grep -q 'ok'
                curl -fsS "http://3.19.44.99/api/version"
                echo ""
                curl -fsS "http://3.19.44.99/api/products?limit=2" | grep -q '"products"'
                echo "PROD smoke test passed: http://3.19.44.99 verified."

                echo "--- DEV vs PROD Image Digests ---"
                echo "DEV:"
                sudo /usr/local/bin/k3s kubectl -n opsflow-dev get pod -l 'app in (opsflow-backend,opsflow-frontend)' -o custom-columns='POD:.metadata.name,IMAGE:.status.containerStatuses[0].image,IMAGE_ID:.status.containerStatuses[0].imageID'
                echo "PROD:"
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod get pod -l 'app in (opsflow-backend,opsflow-frontend)' -o custom-columns='POD:.metadata.name,IMAGE:.status.containerStatuses[0].image,IMAGE_ID:.status.containerStatuses[0].imageID'
              '''
            } catch (err) {
              echo 'PROD verification failed! Triggering automatic kubectl rollout undo...'
              sh '''
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout undo deployment/opsflow-backend || true
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout undo deployment/opsflow-frontend || true
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout status deployment/opsflow-backend --timeout=120s || true
                sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout status deployment/opsflow-frontend --timeout=120s || true
                curl -fsS "http://3.19.44.99/healthz" | grep -q 'ok' || true
              '''
              throw err
            }
          }
        }
      }
    }

    stage('11. Rollback PROD') {
      when {
        expression { return params.ROLLBACK_PROD }
      }
      steps {
        echo '=================================================='
        echo 'STEP 11: Manual Rollback of PROD to Previous Revision'
        echo '=================================================='
        input message: 'Roll back PROD (3.19.44.99) to previous Kubernetes revision?', ok: 'Rollback PROD'
        withCredentials([file(credentialsId: 'k3s-prod-kubeconfig', variable: 'PROD_KUBECONFIG')]) {
          sh '''
            echo "--- Current PROD revision history ---"
            sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout history deployment/opsflow-backend
            sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout history deployment/opsflow-frontend

            sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout undo deployment/opsflow-backend
            sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout undo deployment/opsflow-frontend

            sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout status deployment/opsflow-backend --timeout=180s
            sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod rollout status deployment/opsflow-frontend --timeout=180s

            curl -fsS "http://3.19.44.99/healthz" | grep -q 'ok'
            curl -fsS "http://3.19.44.99/api/version"
            echo ""
            curl -fsS "http://3.19.44.99/api/products?limit=2" | grep -q '"products"'
            echo "PROD rollback verified: http://3.19.44.99 healthy."

            sudo /usr/local/bin/k3s kubectl --kubeconfig="${PROD_KUBECONFIG}" -n opsflow-prod get pods -l 'app in (opsflow-backend,opsflow-frontend)' -o custom-columns='POD:.metadata.name,IMAGE:.status.containerStatuses[0].image,IMAGE_ID:.status.containerStatuses[0].imageID'
          '''
        }
      }
    }
  }

  post {
    always {
      archiveArtifacts artifacts: 'reports/*.txt', allowEmptyArchive: true
    }
  }
}