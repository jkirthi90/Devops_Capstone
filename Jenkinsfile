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
            echo "TODO 1: install requirements-dev.txt"
            echo "TODO 2: run pytest, writing a JUnit report to test-results.xml"
          '''
        }
      }
      post { always { junit allowEmptyResults: true, testResults: 'api/test-results.xml' } }
    }
    stage('Build') {
      steps {
        echo 'TODO 3: build ./api, tagged $IMAGE:$TAG and $IMAGE:latest'
      }
    }
    stage('Push') {
      steps {
        echo 'TODO 4: log in with the dockerhub credential, push both tags, log out'
      }
    }
  }
}
