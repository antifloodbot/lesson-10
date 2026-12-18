// Змінні AWS_REGION, ECR_REPOSITORY, APP_REPO_*, GITOPS_* задає Terraform (modules/jenkins/values.yaml)
pipeline {
  agent {
    kubernetes {
      yaml '''
        apiVersion: v1
        kind: Pod
        spec:
          # IAM-роль цього ServiceAccount дозволяє push в ECR
          serviceAccountName: jenkins-agent
          containers:
            - name: kaniko
              image: gcr.io/kaniko-project/executor:v1.24.0-debug
              command: ["/busybox/cat"]
              tty: true
              resources:
                requests:
                  cpu: 250m
                  memory: 512Mi
                limits:
                  memory: 2Gi
            - name: git
              image: alpine/git:v2.49.1
              command: ["cat"]
              tty: true
      '''
    }
  }

  options {
    skipDefaultCheckout()
    disableConcurrentBuilds()
    timeout(time: 30, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '20'))
  }

  stages {
    stage('Checkout app') {
      steps {
        dir('app') {
          script {
            // Саме за цим checkout Jenkins визначає, чи є нові коміти (Poll SCM)
            def app = checkout scmGit(
              branches: [[name: "*/${env.APP_REPO_BRANCH}"]],
              userRemoteConfigs: [[url: env.APP_REPO_URL]]
            )
            // Унікальний тег: номер збірки + коміт застосунку
            env.IMAGE_TAG = "${env.BUILD_NUMBER}-${app.GIT_COMMIT.take(7)}"
          }
        }
      }
    }

    stage('Build and push image') {
      steps {
        container('kaniko') {
          sh '''
            /kaniko/executor \
              --context "dir://$WORKSPACE/app" \
              --dockerfile "$WORKSPACE/app/Dockerfile" \
              --destination "$ECR_REPOSITORY:$IMAGE_TAG"
          '''
        }
      }
    }

    stage('Update Helm chart') {
      steps {
        container('git') {
          withCredentials([gitUsernamePassword(credentialsId: 'github')]) {
            sh '''
              rm -rf gitops
              git clone --depth 1 --branch "$GITOPS_BRANCH" "$GITOPS_REPO_URL" gitops
              cd gitops

              # Змінюємо tag лише в блоці image
              VALUES=charts/django-app/values.yaml
              sed -i "/^image:/,/^[^ ]/ s|^  tag:.*|  tag: \\"$IMAGE_TAG\\"|" "$VALUES"
              grep -qF "  tag: \\"$IMAGE_TAG\\"" "$VALUES"

              git config user.name "Jenkins"
              git config user.email "jenkins@localhost"
              git commit -m "Deploy django-app $IMAGE_TAG" "$VALUES"
              git push origin "HEAD:$GITOPS_BRANCH"
            '''
          }
        }
      }
    }
  }
}
