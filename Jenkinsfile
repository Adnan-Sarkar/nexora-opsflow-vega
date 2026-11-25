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
  }

  post {
    always {
      archiveArtifacts artifacts: 'reports/*.txt', allowEmptyArchive: true
    }
  }
}