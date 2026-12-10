module.exports = {
  apps: [
    {
      name: "parsswim-api",
      script: "backend/server.js",
      cwd: __dirname,
      env: {
        NODE_ENV: "production",
        PORT: "4000",
      },
      max_memory_restart: "320M",
    },
    {
      name: "parsswim-web",
      script: "node_modules/next/dist/bin/next",
      args: "start -p 8080",
      cwd: __dirname,
      env: {
        NODE_ENV: "production",
      },
      max_memory_restart: "480M",
    },
  ],
};
