pipeline {
  agent any
  environment {
    IMAGE = 'kirthij90/three-tier-api'
    TRIVY = 'aquasec/trivy:0.77.0'          // NEW: pinned, never latest
  }
  stages {
    stage('Prepare') {
      steps {
        script {
          env.SHORT_SHA = sh(returnStdout: true, script: 'git rev-parse --short HEAD').trim()
          env.TAG = "${env.BUILD_NUMBER}-${env.SHORT_SHA}"
        }
        echo "Building ${IMAGE}:${TAG}"
      }
    }
    stage('Test') {
      steps {
        dir('api') {
          sh '''
            python3 -m venv .venv
            . .venv/bin/activate
            pip install -q -r requirements-dev.txt
            pytest -q --junitxml=test-results.xml --cov=app --cov-report=xml:coverage.xml
          '''
        }
      }
      post { always { junit allowEmptyResults: true, testResults: 'api/test-results.xml' } }
    }
    stage('SonarQube scan') {                       // NEW
      steps {
        script {
          def scanner = tool 'sonar-scanner'
          withSonarQubeEnv('sonarqube') {
            sh "${scanner}/bin/sonar-scanner -Dsonar.projectKey=three-tier-api -Dsonar.sources=api -Dsonar.exclusions=api/tests/**,api/.venv/** -Dsonar.python.version=3"
          }
        }
      }
    }
    stage('Quality gate') {                         // NEW
      steps {
        timeout(time: 5, unit: 'MINUTES') {
          waitForQualityGate abortPipeline: true
        }
      }
    }
    stage('Build') {
      steps {
        sh 'docker build -t "${IMAGE}:${TAG}" -t "${IMAGE}:latest" api'
      }
    }
    stage('Trivy scan') {                           // NEW
      steps {
        sh '''
          docker run --rm \
            -v /var/run/docker.sock:/var/run/docker.sock \
            -v trivy-cache:/root/.cache \
            "$TRIVY" image --severity CRITICAL --exit-code 1 --ignore-unfixed "$IMAGE:$TAG"
        '''
      }
    }
    stage('Push') {
      steps {
        withCredentials([usernamePassword(credentialsId: 'dockerhub',
            usernameVariable: 'DH_USER', passwordVariable: 'DH_TOKEN')]) {
          sh '''
            echo "$DH_TOKEN" | docker login -u "$DH_USER" --password-stdin
            docker push "$IMAGE:$TAG"
            docker push "$IMAGE:latest"
            docker logout
          '''
        }
      }
    }
    stage('Bump manifest') {                        // NEW: the hand-off to Argo CD
      steps {
        withCredentials([usernamePassword(credentialsId: 'github',
            usernameVariable: 'GH_USER', passwordVariable: 'GH_TOKEN')]) {
          sh '''
            git config user.name  "jenkins-ci"
            git config user.email "jenkins-ci@localhost"
            git fetch origin main
            git checkout -B main origin/main
            sed -i "s|image: .*three-tier-api:.*|image: $IMAGE:$TAG|" k8s/api.yaml
            git add k8s/api.yaml
            git commit -m "deploy: api $TAG"
            git push "https://$GH_USER:$GH_TOKEN@github.com/jkirthi90/Devops_Capstone.git" main
          '''
        }
      }
    }
  }
}
