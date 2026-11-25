pipeline {
  agent any

  options {
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '50'))
  }

  triggers {
    pollSCM('H/2 * * * *')
  }

  stages {
    stage('1. Checkout main') {
      steps {
        echo '=================================================='
        echo 'STEP 1: Cloning main branch from GitHub'
        echo '=================================================='
        git branch: 'main',
            credentialsId: 'github-opsflow-readonly',
            url: 'https://github.com/tanvirh47/nexora-opsflow-vega.git'
      }
    }

    stage('2. Backend Tests') {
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
      steps {
        echo '=================================================='
        echo 'STEP 3: Building backend and frontend Docker images'
        echo '=================================================='
        sh 'NO_IMPORT=1 bash scripts/build-images.sh'
      }
    }

    stage('4. Trivy Security Scan') {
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
              -o "/dev/stdout" "$img" | tee "reports/${name}-trivy.txt"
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

    stage('5. Push to Amazon ECR') {
      environment {
        AWS_REGION            = 'us-east-2'
        AWS_ACCESS_KEY_ID     = credentials('aws-ecr-access-key-id')
        AWS_SECRET_ACCESS_KEY = credentials('aws-ecr-secret-access-key')
      }
      steps {
        echo '=================================================='
        echo 'STEP 5: Publishing scanned images to Amazon ECR'
        echo '=================================================='
        sh '''
          GIT_SHA=$(git rev-parse --short=7 HEAD)

          ACCOUNT_ID=$(docker run --rm \
            -e AWS_ACCESS_KEY_ID \
            -e AWS_SECRET_ACCESS_KEY \
            -e AWS_DEFAULT_REGION="${AWS_REGION}" \
            amazon/aws-cli sts get-caller-identity --query Account --output text | tr -d '\\r')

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
            docker push "${remote_img}"
          done
        '''
      }
    }
  }

  post {
    always {
      archiveArtifacts artifacts: 'reports/*.txt', allowEmptyArchive: true
    }
  }
}
