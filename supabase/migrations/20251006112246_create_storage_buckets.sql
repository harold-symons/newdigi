-- Create storage bucket for post media
   INSERT INTO storage.buckets (id, name, public)
   VALUES ('post-media', 'post-media', true);