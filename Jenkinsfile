pipeline {
    agent any

    options {
        timestamps()
    }

    environment {
        AWS_DEFAULT_REGION = 'eu-north-1'
        AWS_ACCOUNT_ID = '248189933394'
        ECR_REGISTRY = '248189933394.dkr.ecr.eu-north-1.amazonaws.com'
        ECR_REPOSITORY = 'test'
        EC2_HOST = '51.20.183.20'
        IMAGE_TAG = "github-${BUILD_NUMBER}"
    }

    stages {

        stage('Checkout GitHub') {
            steps {
                checkout scm
            }
        }

        stage('Check Tools') {
            steps {
                sh '''
                    docker --version
                    aws --version
                '''
            }
        }

        stage('Build Docker Image') {
            steps {
                sh '''
                    docker build -t $ECR_REPOSITORY:$IMAGE_TAG .
                '''
            }
        }

        stage('Authenticate with AWS ECR') {
            steps {
                withCredentials([[
                    $class: 'AmazonWebServicesCredentialsBinding',
                    credentialsId: 'ECR'
                ]]) {
                    sh '''
                        aws sts get-caller-identity

                        aws ecr get-login-password \
                          --region $AWS_DEFAULT_REGION |
                        docker login \
                          --username AWS \
                          --password-stdin $ECR_REGISTRY
                    '''
                }
            }
        }

        stage('Push Image to ECR') {
            steps {
                withCredentials([[
                    $class: 'AmazonWebServicesCredentialsBinding',
                    credentialsId: 'ECR'
                ]]) {
                    sh '''
                        docker tag \
                          $ECR_REPOSITORY:$IMAGE_TAG \
                          $ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG

                        docker push \
                          $ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG
                    '''
                }
            }
        }

        stage('Deploy to EC2') {
            steps {
                sshagent(credentials: ['ec2-test-deploy-key']) {
                    sh '''
                        ssh ubuntu@$EC2_HOST "
                            set -e

                            IMAGE='$ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG'

                            aws ecr get-login-password \
                              --region eu-north-1 |
                            docker login \
                              --username AWS \
                              --password-stdin $ECR_REGISTRY

                            docker pull \\$IMAGE

                            docker rm -f ecr-cicd-test 2>/dev/null || true

                            docker run -d \
                              --name ecr-cicd-test \
                              --restart unless-stopped \
                              -p 127.0.0.1:8097:80 \
                              \\$IMAGE

                            sleep 3
                            curl -fsS http://127.0.0.1:8097/
                        "
                    '''
                }
            }
        }
    }

    post {
        success {
            echo 'GitHub to Jenkins to ECR to EC2 deployment successful!'
        }

        failure {
            echo 'Pipeline failed. Check Console Output.'
        }
    }
}
