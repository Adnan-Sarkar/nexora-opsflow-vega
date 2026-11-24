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
  }
}