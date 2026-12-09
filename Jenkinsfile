// Project 2 skeleton: replace each TODO echo with a real step.
// Hints and the TODO 4 solution are in the guide, Project 2 Step 5.
pipeline {
  agent any
  environment {
    IMAGE = 'kirthij90/three-tier-api'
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
            pytest -q --junitxml=test-results.xml
          '''
        }
      }
      post { always { junit allowEmptyResults: true, testResults: 'api/test-results.xml' } }
    }
    stage('Build') {
      steps {
        sh 'docker build -t "${IMAGE}:${TAG}" -t "${IMAGE}:latest" api'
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
  }
}
