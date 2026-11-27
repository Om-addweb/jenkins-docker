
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
                        ssh ubuntu@$EC2_HOST \
                          "bash -s -- '$ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG' '$ECR_REGISTRY' '$AWS_DEFAULT_REGION'" <<'REMOTE'

                            set -Eeuo pipefail

                            IMAGE="$1"
                            ECR_REGISTRY="$2"
                            AWS_DEFAULT_REGION="$3"

                            echo "Authenticating EC2 with ECR..."

                            aws ecr get-login-password \
                              --region "$AWS_DEFAULT_REGION" |
                            docker login \
                              --username AWS \
                              --password-stdin "$ECR_REGISTRY"

                            echo "Pulling new image: $IMAGE"

                            docker pull "$IMAGE"

                            echo "Checking previous container..."

                            PREVIOUS_IMAGE=$(docker inspect \
                              --format='{{.Image}}' \
                              ecr-cicd-test 2>/dev/null || true)

                            rollback() {
                                echo "Deployment failed. Starting rollback..."

                                docker rm -f ecr-cicd-test 2>/dev/null || true

                                if [ -n "$PREVIOUS_IMAGE" ]; then
                                    docker run -d \
                                      --name ecr-cicd-test \
                                      --restart unless-stopped \
                                      -p 127.0.0.1:8097:80 \
                                      "$PREVIOUS_IMAGE"

                                    echo "Rollback successful."
                                else
                                    echo "No previous image available for rollback."
                                fi
                            }

                            echo "Removing previous test container..."

                            docker rm -f ecr-cicd-test 2>/dev/null || true

                            echo "Starting new container..."

                            if ! docker run -d \
                              --name ecr-cicd-test \
                              --restart unless-stopped \
                              -p 127.0.0.1:8097:80 \
                              "$IMAGE"; then

                                rollback
                                exit 1
                            fi

                            echo "Checking application health..."

                            HEALTH_OK=false

                            for attempt in 1 2 3 4 5; do

                                if curl -fsS http://127.0.0.1:8097/; then
                                    HEALTH_OK=true
                                    break
                                fi

                                echo "Health check attempt $attempt failed."
                                sleep 3

                            done

                            if [ "$HEALTH_OK" != "true" ]; then
                                echo "New deployment health check failed."

                                rollback
                                exit 1
                            fi

                            echo "New deployment successful!"

REMOTE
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
