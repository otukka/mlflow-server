FROM nginx:latest

# Install adduser
RUN apt-get update && apt-get install -y adduser



RUN adduser --system nginx && \
mkdir /out && chown -R nginx:nginx /out && \
mkdir /work && chown -R nginx:nginx /work && \
mkdir -p /home/nginx && chown -R nginx:nginx /home/nginx 

# USER nginx
# WORKDIR /work

