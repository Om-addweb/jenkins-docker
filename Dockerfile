FROM nginx:alpine

RUN echo '<h1>Automatic GitHub Jenkins CI/CD Deployment Successful!</h1>' > /usr/share/nginx/html/index.html

EXPOSE 80
