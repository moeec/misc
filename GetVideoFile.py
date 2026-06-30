import requests

def get_video_details(video_id, api_key):
    # Target endpoint URL
    url = "https://www.googleapis.com/youtube/v3/videos"
    
    # Define query parameters required by the API
    params = {
        "part": "snippet,statistics,contentDetails", # Properties to return
        "id": video_id,                              # Target YouTube video ID
        "key": api_key                               # Your Google API credential key
    }
    
    try:
        # Make the GET request to the Google API
        response = requests.get(url, params=params)
        
        # Raise an exception for HTTP errors (e.g., 400, 403, 404, 500)
        response.raise_for_status()
        
        # Parse response payload into a JSON dictionary
        data = response.json()
        return data

    except requests.exceptions.RequestException as e:
        print(f"An error occurred: {e}")
        return None

# --- Example Execution ---
if __name__ == "__main__":
    # Replace with your actual Google API key
    MY_API_KEY = "YOUR_API_KEY_HERE"
    
    # Target YouTube video ID (Example: 'dQw4w9WgXcQ')
    TARGET_VIDEO_ID = "dQw4w9WgXcQ"
    
    video_data = get_video_details(TARGET_VIDEO_ID, MY_API_KEY)
    
    if video_data and "items" in video_data and len(video_data["items"]) > 0:
        video_item = video_data["items"][0]
        
        # Extract desired variables from parsed JSON payload
        title = video_item["snippet"]["title"]
        view_count = video_item["statistics"].get("viewCount", "N/A")
        like_count = video_item["statistics"].get("likeCount", "N/A")
        
        print(f"Title: {title}")
        print(f"Views: {view_count}")
        print(f"Likes: {like_count}")
    else:
        print("No video data found or invalid Video ID.")
