# Database Schema
Model classes define the database schema and the Pocketbase access rules.
After changing them, run "livetime schema update localhost:{port}". For the databases of the merge and of production, call tell_user_to_run_later with after_merge "livetime schema update localhost:{port}" and before_deploy "livetime schema update example.com", never write them in your reply. Only if you have no such tool, tell the user to run them after the merge.
