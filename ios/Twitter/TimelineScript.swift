// Runs before page code. Only process existing first-party timeline responses.
// Never issue requests or inspect request headers, cookies or form fields.
enum TimelineScript {
    static let source = #"""
(() => {
  'use strict';
  const hosts = ['x.com','twitter.com','www.x.com','www.twitter.com'];
  if (location.protocol !== 'https:' || !hosts.includes(location.hostname) || window.__classicTimeline) return;
  const media = new Map();
  const byAsset = new Map();
  function assetKey(raw) {
    if (typeof raw !== 'string') return;
    const path = raw.match(/^https:\/\/(?:video|pbs)\.twimg\.com\/([^?#]+)/i)?.[1];
    return path?.match(/^(?:ext_tw_video|amplify_video)(?:_thumb)?\/(\d+)\//)?.[1]
      || path?.match(/^tweet_video(?:_thumb)?\/([\w-]+)\./)?.[1];
  }
  function index(map,key,value,limit) {
    if (!key) return;
    map.delete(key);
    map.set(key,value);
    if (map.size > limit) map.delete(map.keys().next().value);
  }
  const stats = { removed:0, breaks:0, failed:0 };
  let options = { hidePromoted:true, hidePremium:true };
  window.__classicTimeline = {
    stats, lookup:id => media.get(id), assetKey, forAsset:key => byAsset.get(key),
    update:next => { options = {...options,...next}; }
  };
  function eligible(raw) {
    if (!raw || /^\/(?:i\/flow|login|signup|account|messages|i\/chat)(?:\/|$)/i.test(location.pathname)) return false;
    try {
      const u = new URL(raw);
      return u.protocol === 'https:' && [...hosts,'api.x.com','api.twitter.com'].includes(u.hostname)
        && /timeline|home|tweet|search|explore|profile|recommend|thread|video|media|conversation|listlatest|bookmarks|communities|trends/i.test(u.pathname)
        && !/auth|login|messages|\/dm\/|settings|upload|create|delete|update|mutation/i.test(u.pathname);
    } catch { return false; }
  }
  function remember(tweet,parentID) {
    const id = tweet.id_str || tweet.rest_id || parentID;
    const items = tweet.extended_entities?.media ?? tweet.entities?.media ?? tweet.mediaDetails;
    if (!Array.isArray(items)) return;
    const clips = [];
    for (const item of items) {
      if (!['video','animated_gif'].includes(item?.type)) continue;
      const variants = item.video_info?.variants ?? item.videoInfo?.variants ?? [];
      if (!Array.isArray(variants)) continue;
      const urls = variants.filter(v=>typeof v?.url === 'string' && /^https:\/\/(?:video|pbs)\.twimg\.com\//i.test(v.url))
        .sort((a,b)=>(b.bitrate || 0)-(a.bitrate || 0)).map(v=>v.url);
      if (item.media_url_https?.split('?')[0].endsWith('.gif')) urls.unshift(item.media_url_https);
      if (!urls.length) continue;
      const clip = {gif:item.type === 'animated_gif', urls:[...new Set(urls)].slice(0,24)};
      clips.push(clip);
      for (const key of [item.id_str, item.media_key?.split('_').pop(), assetKey(item.media_url_https), ...urls.map(assetKey)]) {
        index(byAsset,key,clip,640);
      }
    }
    if (!clips.length) return;
    if (/^\d+$/.test(id || '')) index(media,id,clips,240);
  }
  // Only follow presentation wrappers. Never inspect quoted tweets, user
  // verification, arbitrary text or generic placement tracking as ad signals.
  function commercial(node, depth=0) {
    if (!node || typeof node !== 'object' || depth > 7) return false;
    const id = node.entryId || node.entry_id || '';
    const kind = node.__typename || node.itemType || node.entryType;
    if (options.hidePromoted && (
      /^(?:promoted(?:tweet|trend|user|video|account)?|sponsored|ad-slot|ad-tweet)(?:[-_:]|$)/i.test(id)
      || /^(?:Timeline)?(?:PromotedTweet|PromotedTrend|PromotedUser|PromotedVideo|AdSlot|VideoAd|SponsoredRecommendation)$/.test(kind)
      || node.promotedMetadata || node.promoted_metadata || node.adMetadata || node.ad_metadata
      || node.isPromoted === true || node.is_promoted === true)) return true;
    if (options.hidePremium && (/^(?:premium-upsell|premium-signup|subscribe-prompt)(?:-|$)/i.test(id)
      || /^(?:Timeline)?(?:PremiumUpsell|SubscriptionUpsell|PremiumSignup)$/.test(kind))) return true;
    return ['content','item','itemContent','item_content','tweet','tweet_results','result','legacy','clientEventInfo']
      .some(k=>commercial(node[k],depth+1));
  }
  const separator = x => /^separator(?:-|$)/i.test(x?.entryId) || x?.content?.entryType === 'TimelineSeparator';
  function prune(list) {
    const kept = [];
    let removed = false;
    for (const entry of list) {
      const children = entry?.content?.items;
      const size = Array.isArray(children) ? children.length : 0;
      if (size) prune(children);
      if (commercial(entry) || (size && !children.length)) {
        stats.removed++;
        removed = true;
      } else if (removed && separator(entry) && (!kept.length || separator(kept.at(-1)))) {
        continue;
      } else {
        kept.push(entry);
        removed = false;
      }
    }
    if (removed && separator(kept.at(-1))) kept.pop();
    if (kept.length !== list.length) list.splice(0,list.length,...kept);
  }
  function visit(node,depth=0,parentID) {
    if (!node || typeof node !== 'object' || depth > 55) return;
    if (Array.isArray(node)) { for (const x of node) visit(x,depth+1); return; }
    if (node.extended_entities || node.entities?.media || node.mediaDetails) remember(node,parentID);
    for (const key of Object.keys(node)) {
      const value = node[key];
      if (!value || typeof value !== 'object') continue;
      if (Array.isArray(value)) {
        if (['entries','moduleItems','module_items'].includes(key)) prune(value);
        if (options.hidePromoted && /^(?:video_ads|videoAds|ad_breaks|adBreaks|preRollAds|midRollAds|postRollAds|preroll_ads|midroll_ads|postroll_ads)$/.test(key)) {
          stats.breaks += value.length;
          value.length = 0;
        }
        if (key === 'instructions') {
          for (let i=value.length-1;i>=0;i--) {
            const instruction = value[i];
            if (commercial(instruction?.entry) || commercial(instruction?.replaceEntry?.entry)) {
              value.splice(i,1);
              stats.removed++;
            }
          }
        }
      }
      visit(value,depth+1,key === 'legacy' ? node.rest_id : undefined);
    }
  }
  function process(data) {
    try { visit(data); } catch { stats.failed++; }
    return data;
  }
  function processText(text) {
    if (typeof text !== 'string' || !/"(?:entries|instructions|moduleItems|extended_entities|mediaDetails|video_info|video_ads|videoAds|ad_breaks|adBreaks|\w+RollAds|\w+roll_ads)"/.test(text)) return text;
    try {
      const n = stats.removed + stats.breaks;
      const data = process(JSON.parse(text));
      return n === stats.removed + stats.breaks ? text : JSON.stringify(data);
    } catch { return text; }
  }
  if (window.Response) {
    for (const key of ['json','text']) {
      const original = Response.prototype[key];
      Response.prototype[key] = function(...args) {
        const result = original.apply(this,args);
        return eligible(this.url) ? result.then(key === 'json' ? process : processText) : result;
      };
    }
  }
  const cache = new WeakMap();
  for (const key of ['response','responseText']) {
    const proto = XMLHttpRequest.prototype;
    const desc = Object.getOwnPropertyDescriptor(proto,key);
    if (!desc?.get || !desc.configurable) continue;
    Object.defineProperty(proto,key,{...desc,get() {
      const raw = desc.get.call(this);
      if (this.readyState !== 4 || !['','text','json'].includes(this.responseType) || !eligible(this.responseURL)) return raw;
      const prior = cache.get(this);
      if (prior && prior.raw === raw) return prior.result;
      const result = typeof raw === 'string' ? processText(raw) : process(raw);
      cache.set(this,{raw,result});
      return result;
    }});
  }
})();
"""#
}
