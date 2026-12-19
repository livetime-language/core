# Database Schema
Model classes define the database schema and the Pocketbase access rules.
After changing them, run "livetime schema update localhost:{port}". For the databases of the merge and of production, call set_scripts with after_merge "livetime schema update localhost:{port}" and deploy "livetime schema update example.com" (without set_scripts, tell the user to run them after the merge).
